"""Makes an 8-bit copy of the faces' text encoder, beside the full-size one.

ComfyUI's text encoder for FLUX.2 Klein 4B (qwen_3_4b.safetensors) is 8 GB at full size. With the
image model (4 GB) that's more than a 12 GB card holds beside the game, so it spilled into the PC's
RAM and the PC crawled (29 Nov), whatever ComfyUI's switches said. This writes
qwen_3_4b_fp8.safetensors (about 4.4 GB): every layer's weights stored at 8 bits (float8_e4m3fn,
as ComfyUI's own --fp8_e4m3fn-text-enc switch would make them as it loads), the word table and the
norms kept as they are. The game and the art helper use it whenever it's there.

Run by tools/make_small_text_encoder.bat with ComfyUI's own Python (it has torch and safetensors):
    python small_text_encoder.py <ComfyUI folder> <log file>
Needs about 5 GB of free RAM and 5 GB of free disk; a minute or two. The full-size file is left
alone. Everything it does goes in the log file too, so it can be checked afterwards.
"""
import os
import shutil
import sys
import time

FULL = "qwen_3_4b.safetensors"
SMALL = "qwen_3_4b_fp8.safetensors"
FP8_MAX = 448.0  # (float8_e4m3fn's largest: anything bigger is clamped, not turned into NaN)

log_file = None


def say(text):
    line = "%s  %s" % (time.strftime("%Y-%m-%d %H:%M:%S"), text)
    print(line, flush=True)
    if log_file is not None:
        with open(log_file, "a", encoding="utf-8") as out:
            out.write(line + "\n")


def kept_full(name, tensor, torch):
    """Whether a tensor stays as it is: anything not a 2D layer weight (norms, biases), and the word table."""
    if tensor.ndim != 2 or not name.endswith(".weight"):
        return True
    if "embed" in name or "norm" in name or "lm_head" in name:
        return True
    return tensor.dtype not in (torch.bfloat16, torch.float16, torch.float32)


def main():
    global log_file
    if len(sys.argv) < 2:
        print("usage: small_text_encoder.py <ComfyUI folder> [log file]")
        return 2
    folder = sys.argv[1].strip().strip('"').rstrip("\\/")
    if len(sys.argv) > 2:
        log_file = sys.argv[2]
        os.makedirs(os.path.dirname(os.path.abspath(log_file)), exist_ok=True)
    say("making the 8-bit text encoder")
    encoders = os.path.join(folder, "ComfyUI", "models", "text_encoders")
    src = os.path.join(encoders, FULL)
    dst = os.path.join(encoders, SMALL)
    if not os.path.isfile(src):
        say("FAILED: no %s in %s" % (FULL, encoders))
        return 1
    if os.path.isfile(dst):
        say("already there: %s (%.2f GB). Delete it to make it again." % (dst, os.path.getsize(dst) / 2**30))
        return 0
    free = shutil.disk_usage(encoders).free
    if free < 5 * 2**30:
        say("FAILED: only %.1f GB free on that drive; it needs about 5" % (free / 2**30))
        return 1
    import torch
    from safetensors import safe_open
    from safetensors.torch import save_file
    if not hasattr(torch, "float8_e4m3fn"):
        say("FAILED: this torch (%s) has no float8_e4m3fn" % torch.__version__)
        return 1
    say("torch %s; reading %s (%.2f GB)" % (torch.__version__, src, os.path.getsize(src) / 2**30))
    started = time.time()
    out = {}
    cast = kept = 0
    clamped = 0
    with safe_open(src, framework="pt", device="cpu") as f:
        metadata = f.metadata() or {}
        names = list(f.keys())
        for i, name in enumerate(names):
            tensor = f.get_tensor(name)
            if kept_full(name, tensor, torch):
                out[name] = tensor.contiguous()
                kept += 1
            else:
                big = int((tensor.abs() > FP8_MAX).sum())
                clamped += big
                out[name] = tensor.clamp(-FP8_MAX, FP8_MAX).to(torch.float8_e4m3fn).contiguous()
                cast += 1
            del tensor
            if (i + 1) % 100 == 0:
                say("  %d of %d tensors" % (i + 1, len(names)))
    say("%d tensors to 8 bits, %d kept as they were, %d values clamped to +/-%g" % (cast, kept, clamped, FP8_MAX))
    if cast == 0:
        say("FAILED: nothing to make 8-bit (not the file expected?)")
        return 1
    metadata = {str(k): str(v) for k, v in metadata.items()}
    metadata["ktbt_note"] = "8-bit (float8_e4m3fn) copy of %s's layer weights, made by KTBT's tools/small_text_encoder.py" % FULL
    part = dst + ".part"
    say("writing %s" % dst)
    save_file(out, part, metadata=metadata)
    del out
    # Checked before it's given its name: every tensor there, the layers 8-bit.
    with safe_open(part, framework="pt", device="cpu") as f:
        back = list(f.keys())
        eight = 0
        for name in back:
            try:
                eight += f.get_slice(name).get_dtype() in ("F8_E4M3", "F8_E4M3FN")
            except AttributeError:  # (an older safetensors: read the tensor itself)
                eight += f.get_tensor(name).dtype == torch.float8_e4m3fn
    if len(back) != len(names) or eight != cast:
        say("FAILED: the copy has %d tensors (%d 8-bit), not %d (%d)" % (len(back), eight, len(names), cast))
        os.remove(part)
        return 1
    os.replace(part, dst)
    say("done in %.0fs: %s, %.2f GB (the full-size one %.2f GB, left alone)" % (
        time.time() - started, SMALL, os.path.getsize(dst) / 2**30, os.path.getsize(src) / 2**30))
    say("the game and the art helper use it from their next start of ComfyUI")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except MemoryError:
        say("FAILED: ran out of RAM (close the game and other big programs, and try again)")
        sys.exit(1)
    except Exception as problem:  # (said in the log, so it can be checked from there)
        say("FAILED: %s: %s" % (type(problem).__name__, problem))
        sys.exit(1)

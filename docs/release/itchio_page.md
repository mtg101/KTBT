# Making the itch.io page

Step by step, top to bottom of itch's page. Open the game's **Edit game** page on itch.io (Dashboard → Korean Tent Bar Tropes → Edit game), then do each step in turn.

For a **text file**, open it, select all (Ctrl+A), copy (Ctrl+C), then paste into the field on itch.
For an **.html file**, first click the **`<>`** button at the left of the itch box's toolbar, paste, then click **`<>`** again.

## Edit game

1. **Title:** Korean Tent Bar Tropes (already there).
2. **Short description or tagline:** paste [01_short_description.txt](itch/01_short_description.txt).
3. **Classification:** Games. **Kind of project:** Downloadable. **Release status:** In development.
4. **Pricing:** click **No payments**.
5. **Uploads:** under ktbt-windows.zip, click **Change display name** and paste [02_upload_display_name.txt](itch/02_upload_display_name.txt). Leave it as Executable, with Windows ticked.
6. **Upload Cover Image** (top right): upload [cover.png](itch/cover.png).
7. **Gameplay video or trailer:** paste [07_trailer_link.txt](itch/07_trailer_link.txt) (the YouTube link).
8. **Add screenshots:** upload all five: [screenshot_1.png](itch/screenshot_1.png), [screenshot_2.png](itch/screenshot_2.png), [screenshot_3.png](itch/screenshot_3.png), [screenshot_4.png](itch/screenshot_4.png), [screenshot_5.png](itch/screenshot_5.png).
9. **Description:** delete everything in the box, click **`<>`**, paste [03_description.html](itch/03_description.html), click **`<>`** again.
10. **Genre:** Simulation.
11. **Tags:** type each tag from [04_tags.txt](itch/04_tags.txt) and press Enter after each.
12. **AI generation disclosure:** Yes, and tick all four: Graphics, Sounds, Text & Dialog, Code.
13. **Statement of AI usage:** paste [05_ai_statement.txt](itch/05_ai_statement.txt).
14. **App store links** and **Custom noun:** leave empty.
15. **Download & install instructions:** click **`<>`**, paste [06_download_install_instructions.html](itch/06_download_install_instructions.html), click **`<>`** again.
16. **Community:** Comments.
17. **Visibility & access:** Draft.
18. Click **Save**.

## Edit theme

19. Click **View page**, then **Edit theme** at the top.
20. **Colours:** BG `#0f1020`, BG 2 `#1a1b33`, Text `#efe6d2`, Link `#f2c14a`. Under **More options…**: Button `#c8443a`, Button text `#fff5e6`, Border `#2a2b45`.
21. **Font:** Lato. **Size:** Medium. **Screenshots:** Sidebar.
22. **Banner:** upload [banner.png](itch/banner.png).
23. **Background:** upload [background.png](itch/background.png). If it asks: don't repeat, at the bottom, fixed.
24. Click **Save**.

## Still to come

- The real trailer, from a night recorded at full size (the one on YouTube now is a stand-in): `python tools/trailer.py` cuts it again; upload it, put its link in [itch_fields.md](itch_fields.md), and paste it into step 7.
- If the wording changes, Claude edits [itch_fields.md](itch_fields.md) and runs `python tools/release.py --page`, which rewrites the files above.

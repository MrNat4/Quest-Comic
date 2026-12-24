# Quest Comic controls

## While reading

| Meta Touch input | Action |
| --- | --- |
| Right A | Next page or spread |
| Left X | Previous page or spread |
| Right B | Open the reading menu |
| Left Y | Open the library |
| Right stick left or right | Flick once to turn. Return to center for the next turn |
| Right stick up or down | Enlarge or shrink the physical book |
| Left stick | Pan across zoomed artwork or a page taller than the viewing window |
| Left stick click | Recenter at the current viewing angle and saved distance |
| Right stick click | Fit the complete page or spread and reset pan and zoom |
| Hold either grip | Move and rotate the book with that controller. Release to leave it in place |
| Right trigger + either grip | Translate in any direction with the gripping hand. Wrist rotation and scale stay locked |
| Hold both grips | Spread your hands to enlarge the book or bring them together to shrink it |
| Left grip + right stick up or down | Move farther away or closer |
| Left grip + right stick left or right | Rotate counterclockwise or clockwise |
| Left trigger + right stick up or down | Zoom into or out of the artwork within the panel |
| Left grip + A | Toggle a bookmark on the current page |
| Left grip + X | Open this comic's bookmarks |
| Left grip + B | Reset placement, size, distance, rotation, pan, fit and zoom |
| Left grip + Y | Open the master index |

Press the modifier first. Center the stick between gestures. A horizontal flick must pass 72% travel and return below 25% to rearm. Moving vertically to resize locks out turning for that stroke. On open pages A and X follow the book’s logical order. Right-to-left mode reverses spread placement and horizontal flick direction.

## Position and comfort

- For translation only, hold the **right trigger** first and squeeze **one** grip. Move the gripping hand sideways, up or down, toward you or away. Release the trigger to return to normal grabbing. Both grips together take priority for resizing.
- In **Settings → Display and movement**, try **Grip smoothing** at Off, 12, 24 or 40 ms. Start with 12 ms and decrease it if movement feels delayed. **Movement sensitivity** ranges from 50% to 150% for one-hand movement. At 100% the controller and book translate the same distance once smoothing settles.
- **Edge antialiasing** requests Off, 2×, 4× or 8× MSAA. Compare text and outer edges at the same angle and distance. If motion becomes uneven at a higher setting, try 2× or Off. Hardware may limit the actual sample count.

- For a left-grip shortcut, hold your left hand steady while pressing the button or moving the right stick. Left-handed repositioning begins after about 2 cm of movement or 4° of rotation. Using a shortcut reserves the squeeze until you release the left grip.
- To resize, hold both grips and move your hands around the point you want to keep in place. The midpoint between the hands projects onto the page and follows your hands as you move. Release one grip to continue positioning with the other. Physical resizing preserves the page proportions and your current zoom.
- For reclining or lying down, look toward the desired reading position and click the left stick. Recenter uses the full head orientation. Turning your head afterwards leaves the book in place.
- In **Settings → Reading comfort**, set the preferred tilt from 0° to 45°. At 0° the page faces you directly. Increase the angle to bring the lower edge closer. Recenter and Reset view both honor your preference. Each comic remembers its additional grip rotation separately.
- **Reading comfort** also controls the temporary page numbers. Move them higher or lower, adjust size, color, opacity, font style and duration, or turn them off. Warnings and bookmark confirmations stay visible. **Reset reading comfort** restores the default tilt and page indicators for every comic.

## Menus

Aim either controller and pull its trigger to select. Release before selecting another control. Scroll with either thumbstick or the list's **Previous** and **Next** buttons. **B** goes back one screen, then returns to an open comic. **Y** opens the library or returns from the library to the current book. The initial library stays open until you choose a comic or exit. Reading gestures are disabled in menus.

- **Jump to page** accepts a one-based page number. Alternatively, point at the page slider, pull and drag, release, then choose **Go to page**.
- **Fit page** shows the full artwork. **Fit width** fills the panel horizontally and starts at the top of a tall page. Pan down to continue reading. To keep more text visible without cropping, change physical size or distance.
- **Settings → Controls reference** lists the mappings in the headset. Settings controls defaults for newly imported comics. Use the reading menu to change an existing comic.

## Book and covers

Open **B → Book and covers** while reading or **Settings → Book and covers** from the library.

- Choose **Flat**, **Curved** or **Physical**. Adjust **Center fold** and **Page curvature** independently on the latter two surfaces. Set both to Off for straight pages with a physical binding.
- **Front cover** and **Rear cover** close the book for inspection. Use either grip to rotate it. Press **X** to flip it or **B** for explicit front and rear choices. Press **A** to open it at your reading position. Changing the pose during inspection is temporary.
- The front defaults to the first archive image, the rear to the last. Use **B → Page options** while reading to choose other images. Select **Plain board** under **Rear of this book** if the publication lacks a rear illustration.
- **Open library books** sets the global behavior. Choose **Resume**, **First page** or **Closed**. **Open this book** overrides it for the current publication. **Default** restores inheritance. **Continue reading** in the library jumps directly to the most recent book’s saved page.
- **First page** and **Last page** follow the current visible sequence. **Resume saved** returns to the position recorded when you opened the book, even after a jump. Selecting a page for reading updates progress. Cover inspection leaves it unchanged.
- **Spread turn** defaults to **Instant**. Fast, Medium and Slow take 240, 450 and 750 ms respectively. Animation needs two full, readable, similarly sized spreads at normal zoom. Use **Fit page**. Single pages, cropped views and large layout changes turn instantly.
- **Page-turn sound** is off by default. To enable it, supply a WAV sound effect you own or have permission to use, up to 512 KiB and three seconds. After first launch, place it at `/sdcard/Android/data/com.mrnat.questcomic/files/Exchange/page-turn.wav`, then select **Use local WAV**. No audio is bundled.

## Pairing pages

In **Two pages**, turn off **Cover alone** to start with pages 1–2, 3–4 and so on. On the first pair, choose **Offset +1** to start the pair at page 2. Going back now shows page 1 alone. **Offset −1** moves the start of the pair one page earlier. Apply a correction at an insert to change pairing in that section. Earlier sections retain their boundaries. **Reset alignment** clears all manual boundaries for this comic. The separate cover setting and automatic landscape detection still apply.

Choose **Right to left** for manga. Page numbers and annotations always refer to the sorted archive order. The gap buttons adjust the distance between pages in 5 mm steps. Use 0 mm for continuous artwork. New installations default to 0 mm. An upgrade preserves previously saved gaps.

## Bookmarks, notes and return navigation

- The quick bookmark shortcut targets the current page shown in the reading menu header. After a jump this can be the second page of a pair. To choose the exact side, open **Add bookmark** or **Add note** and select the labeled left or right page.
- Select the title or body to type. Use **Caps**, **#+=**, **Space**, **Backspace**, **Left**, **Right**, **Earlier** and **Later** as needed. **Save** commits the entry. **B** discards the draft. Bookmark descriptions and custom titles are optional.
- Open **Comic bookmarks**, **Comic notes** or **Master index**. Use the filters or search, then select an entry to read its page. **Edit** changes text and **Delete** requests confirmation.
- Choose **Back to previous reading position** in the reader or index to retrace jumps. The return stack lasts for the current session.

## Page options

Press **B → Page options**. Choose the left or right page in a spread to assign a front or rear cover, clear a cover, or hide a page. The two skip switches work independently. **Cover alone** isolates the designated covers. Page numbers remain the original sorted numbers, even when a spread contains nonconsecutive pages.

**Show all pages temporarily** lets you unhide individual pages. Jumping to a skipped page via a bookmark, a note or a page number also reveals the full book. Choose **Resume skipping** or switch books to end this temporary view. **Restore original pages and covers** removes cover and visibility choices. Use **Reset alignment** separately to clear pairing offsets.

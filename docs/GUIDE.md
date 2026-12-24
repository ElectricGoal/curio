# Curio guide

Everything Curio does, page by page. For installing, see the [README](../README.md); for the search and decision models, see [MODELS.md](MODELS.md).

## Albums

- An **album** is a folder of photos. Add as many as you like with **+** beside Albums in the sidebar (⌘O), several at once, or by dropping folders on the window or the Dock icon. Subfolders are included.
- Each album has four tabs: **Photos**, **Duplicates**, **Clean Up** and **Filter**. Switching albums keeps the tab you are on.
- Right-click an album to show it in Finder or remove it from Curio; removing never touches the photos. An album on a drive that is not connected stays in the list, dimmed, until the drive is back.

## Browse

- Shows JPEG, PNG, HEIC, WebP, TIFF, BMP and GIF. Sort by name, date or size, and resize thumbnails from the toolbar.
- Browsing needs no index and no model: it works straight away.

## Search by meaning

- **Describe what you want** — "a quiet beach at sunset", "receipts", "dog on a sofa" — and results update as you type.
- **Search by example**: click the image button, drop an image onto the window, or choose **Find Similar** on any photo.
- **Search by part of a photo**: open a photo, choose **Search Area** and drag over the part you mean (the lamp, not the whole room). Curio searches with just that part; words typed afterwards steer it as with any example.
- **Combine an image with words**: after searching by example, type to steer the results — "at night", or "-people" to leave people out. Separate several with commas.
- Until you type, a few example searches sit under the search bar; click one to try it. They are chosen from what the album holds, so each one finds something.
- Searches take milliseconds once the model is loaded. Esc returns to the full library.

## Tags

- **Auto-tags**: Curio tags every indexed photo (beach, food, dogs, sunset, night…) on its own. The folder's most common tags appear under the search bar; click one to see only those photos. A photo's tags also show in the viewer.
- **Your own tags**: search for something ("receipts", "my dog at the beach") and choose **Add as Tag**, or click **+ Tag** after the tags, name it and describe what it gathers ("Photos of…"; the name, if left empty), with a live count of matching photos. Your tags show a bookmark and stay current as new photos are indexed. Names can be up to 40 characters.
- **Managing tags**: right-click any tag to **Rename…**, **Hide** or **Pin** it (pinned tags come first); your own tags also have **Edit Description…** and **Remove Tag**. Hidden tags come back from the **N hidden** menu, and tags that don't fit are under **N more** with the same choices. Tags and these choices are shared across all albums. Removing a tag never touches the photos.

## Clean up clutter

- **Clean Up** gathers likely clutter: screenshots, memes, documents and receipts, whiteboards, blurry shots, dark or blank frames and accidental shots.
- Nothing is selected for you. Click the images you want gone, or **Select All** for a group, then move them to the Trash in one step.

## Filter in steps

- The **Filter** page is a chain of steps, top to bottom. Each step **keeps** or **removes** the images matching a description — "portrait photos of a person", "a product on a plain white background", "a blurry, out of focus photo" — and passes the rest to the next.
- Every step shows how many images went in and how many it took out; click a step to preview what is left after it, or what it removed. **Strictness** (Loose, Balanced, Strict) sets how clearly an image must match.
- Choose a folder, or make one with **New Folder…**, and **Copy** or **Move** the result there. Nothing is overwritten: a clashing name gets a number. The chain is remembered for next time.
- Short, concrete descriptions work best. Image quality ("blurry", "artifacts") is the model's weakest area, so check those steps in the preview.
- Every step has a permanent number (**#1**, **#2**…) that stays the same when steps are moved, and its own **model**: matching the description against the album's search index (instant), the default decision model chosen in Settings, or a specific decision model (Liquid d1-2B or its smaller 4-bit version).
- **Trace a photo**: click any photo in the Filter preview to see its way through the chain — at each numbered step, whether it was kept, passed or removed, and why (how well it fitted the description, or how sure the model was, against what the step needs). The chain marks the same on each node, and the result says whether the photo made it.
- For a step that has to be right, choose a model that **looks at each image**. A second model, [Liquid d1-2B](https://huggingface.co/LiquidAI/d1-2B) (run from Liquid AI's MLX builds, quantized to 8 or 4 bits; see [MODELS.md](MODELS.md)), then looks at every image reaching that step and answers it with yes or no, instead of the step being matched by description. On 83 mixed test images it kept every real "photo of people" where matching by description found 4 of 24, and it did not mistake logos and icons for "a product on a white background".
- Looking is slow — about a third of a second per image on an M4, so a few minutes per thousand — and starts only when you press **Look Now**. You can pause at any time: each answer is kept with the folder, so an image is only ever looked at once per step.
- **Look Now** on one step also answers the later steps that use the same model, in the same pass. Reading the picture is nearly all of the cost (on Liquid d1-2B, 8-bit: about 0.25 s an image for one question, 0.31 s for six), so a chain with several such steps costs little more than one.

## Index once, stay current

- No folder to hand? On the first page, **Try with Sample Photos** makes an album from the desktop pictures that come with macOS (copied into Curio's own data folder) so search can be tried straight away. Remove it from the sidebar like any album.
- Once a search model is installed, a newly added album of up to 5,000 images in a folder Curio can write to indexes itself. A bigger folder waits for you to choose **Index Now**; as the index is kept inside the folder, Curio does not start on its own in one it cannot write to. A panel above the photos shows the progress and the time left, with **Pause**.

  <img src="images/indexing.jpg" width="640" alt="The progress panel while Curio indexes a new album: 16 of 88 images, a few seconds left">

- **Pause and resume** at any time. Work is saved as it goes, so quitting mid-index or unplugging a drive loses nothing; it picks up where it stopped. A full **rebuild** is different: it replaces the index in one piece, so stopping one (the button says **Cancel**) keeps the index you had and starts over next time.
- When images are added or changed, Curio says how many are not searchable yet. **Update Index** (⌘U) reads only those.
- Files that cannot be opened are noted once and not retried on every update.

## Find duplicates

- Finds identical files, near-identical re-saves, or similar shots.
- Marks one image per group to keep: the original rather than "copy of …", and for similar shots the **best shot**, the sharpest and best composed. Click another to keep that instead.
- Extras go to the Trash, so they can be put back: **Put back** in the footer (or Edit ▸ Put Back Last Removed Photos, ⌥⌘Z) returns the last batch to where it was. The same works after Clean Up and after a Filter move. Edit ▸ **Put Back** lists every batch removed since Curio was opened, up to 20, so any of them can go back on its own, whichever album is open.
- A group is called **Identical files** only when every file in it is the same file. Copies of one shot grouped with a different frame are look-alikes to review.
- Files changed, moved or deleted since the last index update are left out, and nothing is trashed if a listed file has gone missing meanwhile.

### Do I already have these?

- **Check a Folder…** on the Duplicates page (or Album ▸ Check a Folder for New Photos…) compares another folder, such as a camera card or Downloads, with the open album. Its photos are sorted into **New** and **Already in this album**: the same file under any name, or the same picture saved again (resized, re-compressed or converted).
- **Copy New into This Album** copies only the new ones, into a folder inside the album named after the one they came from. The originals stay where they are, and the checked folder is only read: no index is written to it.
- A photo the album used to have but no longer does counts as new.

## View

- Click a photo to open it. ←/→ move through the current list, double-click zooms, Space or Esc closes.
- Shows dimensions, size and date. Drag photos out to other apps.

## Private and lightweight

- Everything runs on your Mac's GPU, inside the app: search with Core ML, careful filter steps with MLX. No account; the network is used only to download a model. An interrupted download keeps the files it finished; start it again to continue, and only a file that was cut off starts over.
- Search uses about 0.2–0.4 GB of memory and is ready a fraction of a second after launch.
- A clean, monochrome style that follows your Mac's light or dark appearance, or stays light or dark if you choose one in **Settings**. Everything is in one window, with no title bar.
- A footer along the bottom shows the running task with its progress and a Pause button, then the number of images, what is searchable, the model in use, and the gear for Settings.

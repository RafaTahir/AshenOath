# Cast portrait fitting

The top row in [the comparison](comparison.png) is the dressed cast from review build
`web-greyfen-a89358bebf6d`. The bottom row shows the same actors after fitting.
Left to right are Kael, Tor, Senn and Merrow. [The whole cast](cast.png) uses the
same Godot compatibility renderer, orthographic framing, wardrobe and lighting.
These are neutral asset views. Dialogue, movement and phone playback await review.

## Rebuilding the head pass

Use the project directory at revision `f45bcd0` as the input, with this directory's
recipe and profiles. Use Python 3.12 with NumPy 2.2.6 and zstandard 0.23.0.
Run `python fit.py <separate-output-folder>` with the full path to this script.
The output tree contains the thirteen updated scenes, their fitted variants
and the catalog. Copy them together. Original hashes in `originals.json` guard
the exact surface order and native Godot 4.6 format. A different topology or
source revision needs a deliberate re-fit. Do not run on the finished scenes.

The retained Kael and Anwen A-set UV donors locate folds in the lower face.
Each actor retains their own local shape, skin weights, wardrobe and identity.
The groom profile gives the half width, height, relief, corner fall, centre
part fraction and tip lift. Distances are millimetres. Brow controls give
thickness multiplier, slope and relief. The crease and stubble colours are
baked into existing vertex colours. Anwen keeps her separate face and brow mesh.
The story poses transfer only the changed regions using intact facial landmarks.
Native RSCC compression uses 64 KiB blocks, with a byte-for-byte decode check.

## Texture sources

The seven neighbouring art recipes in this commit retain their portable texture
buffers during resource saving. Rebuild Nera's scar against her fitted face.
For the review build, Kael's pack, Nessa's cuffs and Bracken's jaw retain their
existing mesh and attachments with materials repopulated from those recipes.
Senn's eyes, Vale's ink and the broken shaft use their own original art recipes.
No new external art or runtime dependency was added.

#GetSmackd custom models

Drop an .fbx file here and it appears in the menu on the Model page.
Pick it there and press Launch; the viewer starts over ROB RUN and draws it
on your own character only.

What the viewer reads:
- Binary FBX 7.x, one skinned mesh, up to 4 bone influences per vertex.
- About 1.8 m tall, feet on the origin, character facing +Z.
- A texture beside the model with the same name (yourmodel.png), or inside
  the textures folder next to this file. PNG, JPG and BMP are decoded.
  No readable texture renders the model plain white.

Files created at runtime:
- models.txt lives one level up, beside RobRunPort.exe, and remembers the
  model you picked.

Viewer controls: Insert panel, F2 model on/off, F3 reload, F4 hide or show
your body, F5/F6 scale, F7/F8 rotate, F9 reset, F11 another file, F10 quit.

Keep the game windowed or borderless; the viewer is an overlay, not a
replacement renderer.

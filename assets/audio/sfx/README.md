# Sound effects

Short `.wav` files, exactly these names. The paths are `@export`ed on `level.gd`,
so you can also repoint them per level in the inspector.

| File         | Fires when                          | Notes                                          |
|--------------|-------------------------------------|------------------------------------------------|
| `abduct.wav` | A cow is pulled into the saucer     | Plays in rapid succession, keep it under 300 ms. The game applies ±14% random pitch so repeats do not grate |
| `boost.wav`  | A speed pickup is collected         | Should feel like acceleration, not like a coin |
| `hit.wav`    | The player dies                     | Under 250 ms: the whole death lasts a quarter of a second |
| `goal.wav`   | The goal is reached                 | A sting, not a fanfare. The music fades under it |

Leave **Loop** off in the Import tab for all of these.

No file in this folder is generated. All sound is produced by hand.

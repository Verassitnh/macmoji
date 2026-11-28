# Verification

`Engine.bend` and `Grid.bend` are Bend ports of Macmoji's typing engine (`Sources/MacmojiCore/CompositionEngine.swift`) and the picker's grid navigation. `LAWS.bend` states what must always hold, and `PROOF.bend` proves it for every input.

```sh
bend Verification/PROOF.bend --verdict
```

| Law | Meaning |
| --- | --- |
| `pass_only_when_idle` | A key only reaches the app once the engine has left composition. |
| `marked_in_sync` | The document's marked text always equals the engine's, so a key that reaches the app never lands inside a shortcode. |
| `after_caret_untouched` | Nothing the engine does, and no key it passes on, changes the text after the caret. |
| `inserts_allowed` | The engine only ever inserts nothing, one emoji, `:name` or `:name:`. |
| `query_stays_names` | The query only ever holds name characters. |
| `matches_reference_editor` | Typing and backspace give exactly the text of a simple reference editor, for any keys and any emoji dictionary. |
| `end_session_commits_marked`, `end_session_idles` | Ending a session inserts exactly the marked text and returns to idle. |
| `grid_selection_in_bounds` | Arrow keys in the picker never select past the last emoji. |
| `grid_down_then_up` | Down then up returns to the same emoji whenever the row below has that column. Checked for every grid of one or two sections, not proven in general. |
| `typed_character_kept`, `typed_text_kept`, `pasted_text_kept` | No typed or pasted character is ever lost. |
| `idle_passes_keys` | With no shortcode open, every key reaches the app unchanged. |

`Trace.bend` prints the model's output for every short key sequence, and `MacmojiVerify --bend-trace Verification/Trace.bend` checks that the shipping Swift engine produces exactly the same text.

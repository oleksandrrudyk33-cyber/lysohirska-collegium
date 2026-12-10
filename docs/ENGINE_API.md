# Рушій: контракт для візуального шару

Логіка гри живе в автолоадах (порядок: GameState, Calendar, Economy, Dialogue, Story, Magic, Social, Game).
Візуальний шар (`scenes/`, `scripts/hub.gd`, `scripts/sign_drawing.gd`) лише слухає сигнали й викликає API.

## Запуск тестів
```bash
godot --headless --path . res://tests/test_main.tscn
```

## Діалоги (`Dialogue`)
Сигнали: `scene_started(id)`, `scene_finished(id)`, `line_shown(line)` (speaker, text, note), `choices_shown(options)`,
`cue(name, args)`, `minigame_requested(name, params)`, `name_requested`, `ending_reached(id)`, `journal_added(text)`.
API: `start`, `advance()`, `choose(i)`, `submit_minigame(result)`, `submit_name(text)`, `resolve_speaker`.

### Словник `@cue`
| cue | args | значення |
|---|---|---|
| `bg` | id фону | змінити тло |
| `music` | id треку | змінити музику |
| `sfx` | id звуку | разовий звук |
| `fade_out` | — | затемнення |
| `credits` | — | титри |
| `ui_notice` | текст | сповіщення |
| `party_join` | id друга | друг приєднався |
| `minigame_hint` | текст | підказка до міні-гри |

## Календар і сюжет
`Calendar`: `day`, `slot` (0–2), `advance_slot()` (false, якщо `Story.blocking_scene() != ""`), `sleep()`.
Сигнали: `slot_changed`, `day_changed`, `season_changed`, `holiday_started`, `blocked(scene_id)`, `year_ended`.
`Story`: `blocking_scene()`, `optional_scenes()`, `begin(id)`, `roll_event()`, `cup_standings()`, `quest_state(id)`, `active_quests()`.
Сигнали: `scene_available`, `scene_completed`, `chapter_completed`, `quest_changed`, `game_finished`.

## Економія й магія
`Economy`: `work`, `sell_item`, `buy_pie`, `pawn`, `redeem`, `tuition_for`. Сигнали: `tuition_due`, `tuition_paid`, `loan_changed`, `loan_sold`.
`Magic.cast(word, sign, element, true_name, ritual)` → словник з `ok`/`reason`. `Social.hang_out(friend)`, `Social.gift`.

## Міні-ігри
`Minigames.create(name, params)` повертає логічний об'єкт; UI надсилає результат через `Dialogue.submit_minigame`.

## Збереження
`Game.new_game()`, `Game.save_game(slot)`, `Game.load_game(slot)`.

Формат діалогів: `docs/DIALOGUE_FORMAT.md`.

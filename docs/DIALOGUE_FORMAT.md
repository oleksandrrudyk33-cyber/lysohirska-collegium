# Формат `.dlg`
- `=== id` — вхід у сцену (перед ним неявний `@end`); `== id` — внутрішня мітка для `@goto`.
- `Мовець: текст`, `Мовець (примітка): текст`, `*оповідь*`.
- `~ Мовець: текст` — запасний рядок при пам'яті < 40; `~1 …` — при < 70.
- `? варіант [if умова]` з відступним тілом; `@if/@elif/@else`.
- Підстановки: `{hero}`, `{house}`, `{money}`, `{tuition}`, `{debt}`, `{г:чоловіча|жіноча}` (повні слова).
- Умови: flag, n, trust, mem, tier, syl, has_syl, stolen, house, talan, stat, done, season, day, word, pawned, debt, craft, friends_with, tuition, can_true_name, cup_rank.
- Команди: set, unset, add, trust, house, stat, memory, talan, dribky, syllable, steal, word, loseword, relearn, craft, tuition, pawn, redeem, paytuition, waive, journal, quest, unlock, item, cue, minigame, name, sethouse, decide_house, forgetname, time, sleep, goto, call, ret, end, ending.

# Мобильная интеграция MIKA

Ветка `integration/mobile-production-20261127` создана из локального InfiniteSpace_Develop. Коммит `39e90c97` сохраняет исходное состояние с локальной режиссурой, новыми ресурсами и установленной адаптацией ребуса. Тестовые сборки подготовлены с Godot 4.7.1.

## Сюжет и экспорт

- Сюжетная речь загружается через ResourceLoader из APK или PCK. Для исходных файлов предусмотрена загрузка MP3, Ogg и WAV. Камера, SVG и речь используют отдельные условия готовности. При недоступности ресурса или сигнала срабатывает ограниченное по времени восстановление с диагностикой.
- Сюжет использует CrossroadsRebusTestV1 в фазе `m33_gate_rebus`. Корректное решение запускает выходной комикс, засчитывает единицу кристалла через штатный топливный счётчик и передаёт управление нативной стыковке. Повторный колбэк игнорируется. Во второй концовке подтверждённый рисунок сохраняется в `user://mika_story_ending2_drawing.png`.
- В экспорт входят динамические JSON и локализации. Отдельно восстановлены записи и звуковые эффекты Neural Math. Локализованные полноформатные композиты страниц убраны из пакетов после проверки базы оригиналов и отдельных SVG. Их исходники остаются в Git.
- Комикс загружает текстуры при входе в страницу, держит SVG текущей и ближайшей реплики и освобождает ресурсы при выходе. Переключение языка больше не загружает неактивные страницы.
- Ветки `main` и `develop` остались на исходных коммитах. Сверка использовала `sync/comic-current-20261126` (`c4fbde40`), `develop` (`5a0321d8`), `integration/mvp-main-20261118` (`f2d79668`), `content/planet-game-stories-20261112` (`6c9145c0`) и `release/android-closed-test-20261119` (`f7734bf3`). Вариант закрытого теста использует отдельный товар `full_game_unlock`, поэтому его монетизация не перенесена поверх текущих подписок. Историческая ветка сюжетного рантайма использовалась для сравнения.

[Сюжетные маршруты и индекс 148 фаз](MOBILE_STORY_TRANSITIONS_2026-11-27.md)

## Размеры

| Объект | До, байт | После, байт |
| --- | ---: | ---: |
| Отслеживаемые исходники Git | 1 469 015 340 | 1 530 072 022 |
| Сравнительные Android APK | 1 894 466 212 | 879 145 949 |
| Пакет ресурсов iOS | — | 860 953 804 |

Первое сравнимое подписанное APK было собрано до исключения полноформатных композитов. Итоговое APK на 53,6% меньше и включает дополнительно 1 633 готовых MP3 мини-игр. Базовый Android PCK весил 1 872 520 344 байта. В нём импортированные локализованные композиты занимали 1 089 442 368 байт, а оригиналы с SVG 264 320 300 байт. В новой сборке восстановленный блок озвучки Neural Math занимает 14 103 440 байт. Исходники Git измерены по git ls-tree, кэш импорта и внешние резервные копии в эти числа не входят.

## Графические и игровые тесты

| Проверка | Результат |
| --- | --- |
| Импорт и сцены с Autoload | Godot 4.7.1, без ошибок скриптов в итоговом импорте |
| Фактические ресурсы APK и iOS PCK | 35 страниц × 6 языков, 210 сочетаний в каждом пакете. Найдены таймлайны, оригиналы, SVG, записи, белая страница и сценарий ребуса |
| Комикс на Mac | Реальный OpenGL и сигнал AudioStreamPlayer.finished. Образец первой страницы прошёл на шести языках. Отдельно пройдены RU P02–P06, образцы P06 остальных языков и естественное завершение реплик шторма и белой страницы во всех шести локалях |
| Сохранения | Все 148 фаз записаны на диск. Тест сбрасывает состояние в памяти и проверяет выбор безопасной точки возобновления |
| Свободный мир | `mvp_scene_smoke.gd` прошёл в отдельном профиле. Проверены открытие и возврат из 34 мини-игр, Bubble Care и Space Racing |
| Последние врата | На шести языках проверены решение, один кристалл при свободном месте в баке, устойчивость к повторному колбэку, выходной комикс, стыковка и запись контрольной точки |
| Финалы | Проверены штатные обработчики обеих веток, выбор экипажа и возвращение на Лентис. Для второй ветки подтверждён PNG рисунка |
| Устройство Android | Промежуточная сборка на Lenovo TB336FU прошла пролог до карточки симулятора. Повторная установка итоговой сборки остановилась на нестабильной USB-сессии ADB |
| Проект iOS | Xcode собрал ARM64 для физического устройства без подписи. ARM64-симулятор не собрался из-за среза x86_64 в шаблоне Godot |
| Официальные покупки | Требуется отдельная проверка на лицензионном профиле магазина |
| Полное прохождение | Требуется непрерывное прохождение восьми глав и проверка всех возобновлений на физическом устройстве |

В итоговых APK и iOS PCK также найдены все 2 274 доступных маршрута записанной речи мини-игр из реестра.

Один ранний последовательный тест русской P06 не получил завершение в своём окне ожидания. Повтор P06 в отдельной графической сессии подтвердил естественное завершение записи за 6,9 с вместе с подготовкой кадра. Эти прогоны проверяют отдельные сцены и выборки реплик. Полный прогон всех реплик на всех языках остаётся открытым.

## Проверка прокрутки

Настройки и выбор языка, список глав, энциклопедия и каталог прошли 18 проверок реальной GUI-маршрутизации Godot. Тест использует короткий SubViewport и события касания, протяжки, колеса и тачпада. Список продолжает двигаться после отпускания пальца. Свайп по кнопке не запускает действие. На мобильных индикатор прокрутки скрыт. Свойства глобальной эмуляции мыши сохранены.

Godot 4.7.1 обработал колесо и панорамирование штатно. Обработчик внутри ScrollContainer добавляет прямое сенсорное перетаскивание и отмену нажатия при начале прокрутки. [Исходный код ScrollContainer установленной версии](https://github.com/godotengine/godot/blob/a13da4feb/scene/gui/scroll_container.cpp)

## Память и звук

При графическом тесте на Mac первые кадры с речью обычно завершали пробу за 3,1–8,6 с с учётом длительности самой реплики. Godot измерил примерно 85–88 МБ видеопамяти и 58–61 МБ статической памяти в проверенных сценах. Это измерения тестового проигрывателя. Длительная мобильная проверка памяти, GPU и полного игрового сеанса остаётся открытой.

Пилот Ogg Vorbis 48 kbps на 18 реальных MP3 из мини-игр дал 332 901 байт вместо 756 854. На Mac 30 повторных декодирований каждого файла заняли суммарно 2,41 с пользовательского CPU для MP3 и 2,73 с для Ogg. Пиковый RSS отдельных процессов составил около 24,6–24,8 МБ и 25,0–25,4 МБ соответственно. Измеренное отношение исходного сигнала к ошибке преобразования составило 12,2–21,0 дБ. Музыкальный образец, уже записанный в Ogg, вырос с 1 600 367 до 1 870 312 байт при повторном кодировании. Размер, качество тембра и декодирование на мобильном устройстве требуют отдельного прослушивания и измерения. Поставляемые записи сохранены в оригинальных форматах.

[Таблица озвучки 34 игр и профессор Руны](MOBILE_EDU_VOICE_2026-11-27.md)

## Сборка и откат

```sh
PROJECT="/Users/ivanfeofanov/Projects/InfiniteSpace/InfiniteSpace_Develop"
OUT="/Users/ivanfeofanov/Projects/InfiniteSpace/MobileProduction_20261127/delivery-verified"
ENGINE="/Applications/Godot 4.7.1.app/Contents/MacOS/Godot"

"$ENGINE" --headless --path "$PROJECT" --import
"$ENGINE" --headless --path "$PROJECT" --export-debug "Android Debug (ARM64)" \
  "$OUT/android/InfiniteSpace-mobile-test.apk"
"$ENGINE" --headless --path "$PROJECT" --export-debug "iOS (Xcode project)" \
  "$OUT/ios/InfiniteSpace-iOS.xcodeproj"
xcodebuild -project "$OUT/ios/InfiniteSpace-iOS.xcodeproj" \
  -scheme InfiniteSpace-iOS -sdk iphoneos \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Отладочный Android-пакет использует `com.feofanov.infinitespace.dev`. Bundle ID iOS сохраняется как `com.feofanov.infinitespace`. Для докоммитной базы с локальными правками используется отдельный worktree.

```sh
git -C "$PROJECT" worktree add --detach \
  "/Users/ivanfeofanov/Projects/InfiniteSpace/InfiniteSpace_mobile_baseline" 39e90c97
git -C "$PROJECT" log --reverse --oneline c4fbde40..integration/mobile-production-20261127
```

## Коммиты интеграции

- `39e90c97` chore: preserve local comic production and crossroads baseline
- `bf867698` fix(comic): play exported audio and bound cue waits
- `7c4eca1a` fix(story): mount the installed Last Gates rebus
- `40bb2935` fix(export): package dynamic story and minigame data
- `2ab5abdb` docs(ch01): record broken camera/voice integration handoff and local sync requirements
- `d9c228ed` perf(mobile): load comic sheets on entry and omit redundant page composites
- `dc299edb` fix(comic): allow finished signal dispatch before recovery
- `08450a13` test(mobile): audit exported cue resources and sample rendered voice playback
- `b3530dec` perf(comic): avoid loading inactive pages on locale changes
- `4b2d2815` fix(comic): distinguish natural voice completion from recovery
- `81078e40` test(story): verify Last Gates continuation and allow focused comic runs
- `958be37d` fix(story): persist the confirmed second-ending drawing
- `8f3cc46f` fix(ui): restore touch scrolling with inertia and swipe-safe buttons
- `09a76f17` feat(audio): install verified education voice routes and share speech playback
- `d699d20d` feat(audio): route additional drawing, counting and game feedback events
- `52a0f10a` fix(comic): await finale voice completion before releasing its stream

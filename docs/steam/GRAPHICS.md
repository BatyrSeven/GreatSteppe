# Графика для Steam

23 декабря 2026 · локальный комплект русской версии «Великая степь — 1465». Все десять исходных файлов для полей Steam находятся в [graphics](graphics). [Техническая ведомость](../qa/v920-graphics.json) связывает их с исходными картинами и макетом. Изображения не загружены в Steam.

![Проверка логотипа, центрального фрагмента и миниатюр](../../screenshots/v920-library-proof.png)

Это локальный макет для оценки сочетания двух слоёв. Внизу слева показана центральная область без уменьшения. Справа показаны миниатюры. Перед отправкой ещё предстоит посмотреть результат в клиенте Steam.

## Состав

| Поле | Файл | Размер, пикс. |
|---|---|---:|
| Header Capsule | [header.png](graphics/header.png) | 920 × 430 |
| Small Capsule | [small.png](graphics/small.png) | 462 × 174 |
| Main Capsule | [main.png](graphics/main.png) | 1232 × 706 |
| Vertical Capsule | [vertical.png](graphics/vertical.png) | 748 × 896 |
| Library Capsule | [library.png](graphics/library.png) | 600 × 900 |
| Library Header | [library_header.png](graphics/library_header.png) | 920 × 430 |
| Library Hero | [library_hero.png](graphics/library_hero.png) | 3840 × 1240 |
| Library Logo | [library_logo.png](graphics/library_logo.png) | 1096 × 720 |
| Shortcut Icon | [shortcut.png](graphics/shortcut.png) | 256 × 256 |
| App Icon | [app.jpg](graphics/app.jpg) | 184 × 184 |

Размеры сверены по требованиям Valve к [витрине](https://partner.steamgames.com/doc/store/assets/standard), [библиотеке](https://partner.steamgames.com/doc/store/assets/libraryassets), [значкам](https://partner.steamgames.com/doc/store/assets) и [содержимому обложек](https://partner.steamgames.com/doc/store/assets/rules).

Для библиотеки выбрать размещение слева внизу. Начальный ориентир по ширине логотипа — 17,5% полной панорамы. При прокрутке проверить, что слово «Великая» остаётся на тёмном склоне. Лицо всадника находится в центральной области 860 × 380. Фон поставляется без надписей. У малой капсулы увеличен год. Варианты 184 × 69 и 120 × 45 просмотрены в Godot. Готовые миниатюры генерирует Steam.

[Три картины и запросы к OpenAI image_gen](../AI_CONTENT.md#оформление-магазина) сохранены отдельно. [Логотип и печать](../../tools/art/mint.py) созданы для игры в Blender. Изображения из этого каталога предназначены для оформления. Для галереи и ролика используются кадры прохождения.

## Воспроизведение

После импорта проекта в Godot 4.7.2 выполните команды из корня проекта. Для новой версии используйте свободные пути. Завершение каждого шага с кодом 0 обязательно.

```powershell
godot --path . --windowed --resolution 320x180 --script res://tools/art/store.gd -- res://builds/capsules
godot --headless --path . --script res://tools/art/inspect_store.gd -- res://builds/capsules res://builds/capsules.json
godot --path . --windowed --resolution 320x180 --script res://tools/art/proof_store.gd -- res://builds/capsules res://builds/library-proof.png
```

[Проверка](../../tools/art/inspect_store.gd) декодирует изображения, сверяет комплект, прозрачность, размер и наличие контрольных сумм трёх оригиналов в реестре. Сравните `files` в новой ведомости с сохранённой и осмотрите макет. Для проверки уже отобранных файлов замените `res://builds/capsules` в двух последних командах на `res://docs/steam/graphics`. При различиях на другом видеодрайвере потребуется визуальное сравнение. Заявления о правах и оценка читаемости требуют отдельной проверки.

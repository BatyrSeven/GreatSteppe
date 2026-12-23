# Генеративные инструменты в «Великой степи»

Ревизия 23 декабря 2026. [Состав поставки и сторонние материалы](ASSETS.md) · [Контрольные суммы и происхождение](asset-manifest.json) · [Материалы кампании](campaign-assets.json). Встроенный инструмент OpenAI image_gen используется при разработке. В игре нет вызовов модели или внешних графических сервисов.

## Для анкеты Steam

В [анкете Valve](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) учитываем заранее подготовленные материалы. Проект создаётся с участием OpenAI Codex. Сюда относятся тексты и программный код, правила и данные мира, модели и анимации Blender, процедурные материалы и эффекты, оформление интерфейса, портреты, музыка и звуки. Исходные записи природы и инструментальные сэмплы получены из отдельно указанных библиотек CC0. Во время партии программные правила, шейдеры и анимации работают локально с фиксированным набором ресурсов. Перед отправкой издатель проверяет актуальную формулировку в Steamworks и состав конкретной сборки.

## Условия использования

Для иллюстраций использованы только описания проекта без фотографий, изобразительных референсов и чужих персонажей. Договорные условия для результата определяются типом учётной записи. См. [условия OpenAI для частных пользователей вне ЕЭЗ](https://openai.com/policies/row-terms-of-use/) и [соглашение о сервисах, раздел 4](https://openai.com/policies/services-agreement/). В отношениях с OpenAI клиент получает права на результат в пределах применимого права. Это не гарантия исключительности или правовой охраны. Включение в пакет проверяет правообладатель. Для этих иллюстраций нет внешних графических источников с лицензией CC0. Сведения об ИИ указываются в титрах и в анкете.

## Портреты

Проект Great Steppe, встроенный OpenAI image_gen в Codex, 23.12.2026. Каждый PNG сохранён в исходном виде. Обрезка, тонировка недоступных бойцов и металлическая рамка выполняются [шейдером](../valley/medallion.gdshader). Атласы состоят из вымышленных персонажей. [Каст в игре](../screenshots/v800-people-cast.png) — проверочный экран из теста, отсутствует в поставке. [Проверки](qa/v800-people.txt) содержат выбор старшего, ранение, замещение и возврат после восстановления. Ветви имён и гардеробов выбираются [кодом](../valley/portraits.gd). У регулярных отрядов имена и портреты могут повторяться при исчерпании списка.

## batyrs

[Полководцы, батыры и первые командиры](../valley/art/batyrs.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: ONE square production portrait atlas for an original Central Asian historical strategy game. A precise three-column by three-row texture sheet of nine equal, edge-to-edge square portrait tiles, exactly NINE DISTINCT fictional adult men, one per tile. No border or gutters, no lines or writing at all.
Style: Museum-quality hand-painted historical portrait miniatures, naturalistic gouache with confident painterly strokes and believable anatomy, worn fabrics, expressive subtle emotions, warm bronze rim and ivory sunlight from the upper left, deep cool turquoise shadow, simple moody dark petrol-green painted backgrounds. Vivid individual faces with bright eyes, ruddy cheeks, reflected light. Elegant and serious. Muted jewel colors and metallic threads.
Layout: every head is centered on its own square, eye line halfway down its tile, a large head filling 75 percent height with a little of the shoulders and high collar, clean space around the top and sides of the hat. It must work in a round crop on each square. Keep every figure inside its own cell.
Cast from the Kazakh steppe and Silk Road, circa 1465, left to right:
Top row: confident young Kazakh cavalry leader, black mustache, steel conical helmet with a narrow gold band and teal scarf looking slightly right. Burly forty-five-year-old siege master, broad face and square black beard, tall crimson felt cap trimmed in dark brown fur looking straight ahead. Kind elderly strategist, long silver beard, blue silk cap edged in gray fur, wise eyes looking left.
Middle row: keen clean-shaven young Kazakh officer in a dark round black fox fur hat and a teal coat. Stern broad-nosed thirty-eight-year-old border captain in a low iron helm with cheek guards over mail and an auburn cloak, short dark beard. Weary merchant city's governor in his fifties with a cream wrapped turban, russet beard, russet silk coat.
Bottom row: rugged battle champion aged 38 with a broken nose, full black beard and a conical steel helmet with red wool tassel, indigo coat. Quick young scout aged 24 with a slim face, no facial hair, simple pale felt hat with an upturned brim and green riding coat. Imposing square-jawed rival horseman aged 42 with sparse beard and long drooping mustache, dark fur cap with a gold boss and rust red collar.
Avoid: repeated faces, generic beauty poses, fantasy, oversized crests, modern items, actual historical persons, letters, numbers, watermarks, framing, circles or dividers. Exactly 3 rows and 3 columns. Square canvas, high resolution.
```

## estates

[Владения и брачные союзы](../valley/art/estates.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: ONE square production portrait atlas for an original Central Asian historical strategy game. A precise FOUR-column by FOUR-row texture sheet of SIXTEEN equal edge-to-edge square tiles with no gutters or borders. Exactly one distinct fictional adult per tile.
Style: Museum-quality hand-painted historical portrait miniatures. Naturalistic gouache with confident painterly strokes, fine lifelike anatomy, expressive subtle emotions, warm bronze rim and ivory sunlight from upper left, deep cool turquoise shadow. Simple moody dark petrol-green painted backgrounds. Vivid individual faces with luminous eyes, ruddy cheeks, age lines and reflected light. Elegant, serious, muted jewel colors, metallic threads in worn silk.
Layout: every head centered in its square, eye line halfway down the square, large closeup head filling most of each tile, a little of the shoulders. It must work in a round crop on each tile. Keep figures inside their own cells.
Cast of influential people from the Kazakh steppe and the Silk Road, around 1465, in exact left to right order:
First row — four city governors: portly bearded man age 50 in rich lapis turban, attentive lean man age 40 wearing a brown embroidered skullcap and soft moss coat, stern aging man in cream turban with a thick white beard and red collar, dark bearded man age 36 in madder turban and a shimmering ochre robe.
Second row — a man aged 35 with amber eyes and thin beard in white felt merchant's hat, a proud commanding Kazakh woman clan leader aged 43 in a blue embroidered fur-trimmed hat with gold drop earrings and a crimson riding coat, a burly older man with grey beard in an ochre sheepskin hat, a slender astute nobleman with fine black moustache in an upturned blue felt hat.
Third row — a vigorous broad-faced man with chestnut beard in a low leather riding cap, a wise white-haired man with prominent cheekbones in a dark fur hat with blue silk peak, a laughing bearded man wearing a grey felt hat and a green cloak, a powerfully built grey-bearded man wearing a dark red fur hat with a gold disc.
Fourth row — a unsmiling young man in a gilt-rimmed iron helmet, a thoughtful adult woman aged 30 with black braids under a dark green felt cap and silver earrings, a woman aged 33 in a soft ivory headwrap with an embroidered silk band, a smiling woman aged 28 in a red fur trimmed hat and lapis jeweled earrings.
Avoid repeated faces, fantasy crowns, photographs, exaggerated caricature, modern items, actual historical persons, logos, letters, numbers, watermarks, framing, circles, dividing lines. Exactly 4 rows and 4 columns. Square canvas, high resolution.
```

## captains

[Старшие отрядов](../valley/art/captains.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: ONE square production portrait atlas for an original Central Asian historical strategy game. A precise FOUR-column by FOUR-row texture sheet of SIXTEEN equal edge-to-edge square tiles with no gutters or borders. Exactly one distinct fictional adult man per tile. 16 men total.
Style: Museum-quality hand-painted historical portrait miniatures. Naturalistic gouache with confident painterly strokes, fine lifelike anatomy, expressive subtle emotions, warm bronze rim and ivory sunlight from upper left, deep cool turquoise shadow. Simple moody dark petrol-green painted backgrounds. Vivid faces with bright eyes, slight asymmetries, ruddy cheeks, age lines and reflected light. Tonal jewel colors in worn fabrics, patina, well-kept armor, utilitarian precious details.
Composition: each individual head centered in its square, both eyes visible, eye line halfway down the square, closeup head filling most of each square reaching the edges, with a little of the shoulders. Faces clear and readable within a round crop. Keep every figure inside its own cell.
Cast: sixteen different captains in the Kazakh steppe and the Silk Road circa 1465. Give each a distinct age, temperament, decoration, nose, face shape and expression, hats of traditional felt and fur, leather or steel combat helmets. Left to right:
First row: old city guard with grizzled moustache in a dark iron helmet, sunburnt laughing 32-year-old cavalryman in a brown felt riding cap, youthful thin scout with sharp eyebrows and deep blue turban, short-haired robust young man with a narrow moustache under an iron helmet and red cloth.
Second row: veteran with an angular jaw, thin grey beard and fur-trimmed green hat, clean-shaven man with a crooked nose under a black steel helm, frowning captain in brown leather covered helmet with black beard, observant middle-aged soldier in a high russet cap, dark moustache greying around lips.
Third row: a solemn wiry man in weathered metal helmet and teal scarf, older broad happy man with grey beard and white felt hat, shrewd green-eyed lean man in a red head scarf and chain mail, young clean-shaven man in pale leather helmet and green collar.
Fourth row: stern man with freckles and dark fur cap, older thin man with long silver moustache and low metal helmet with a nose guard, quiet mid-thirties man with short beard under red-brown fur hat, unshaven stocky man in a bright steel conical helmet with green tassel.
Avoid repeated faces, fantasy armor, caricature, glamour, modern items, actual historical persons, logos, lettering, numbers, watermarks, framing, circles, dividing lines. Exactly 4 rows and 4 columns. Square canvas, high resolution.
```

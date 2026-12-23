# Генеративные инструменты в «Великой степи»

Ревизия 23 декабря 2026. [Состав поставки и сторонние материалы](ASSETS.md) · [Контрольные суммы и происхождение](asset-manifest.json) · [Материалы кампании](campaign-assets.json). Встроенный инструмент OpenAI image_gen используется при разработке. В игре нет вызовов модели или внешних графических сервисов.

## Для анкеты Steam

В [анкете Valve](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) учитываем заранее подготовленные материалы. Проект создаётся с участием OpenAI Codex. Сюда относятся тексты и программный код, правила и данные мира, модели и анимации Blender, процедурные материалы и эффекты, оформление интерфейса, портреты, иллюстрации, музыка и звуки. Исходные записи природы и инструментальные сэмплы получены из отдельно указанных библиотек CC0. Во время партии программные правила, шейдеры и анимации работают локально с фиксированным набором ресурсов. Перед отправкой издатель проверяет актуальную формулировку в Steamworks и состав конкретной сборки.

Для V9.2 Codex доработал геометрию яблонь и расстановку растительности в [генераторе Blender](../tools/art/woods.py) и [генераторе посадок](../tools/art/groves.py). В [моделях деревень](../tools/art/rural.py) Codex построил стебли, листья, колосья и затворы, добавил рост и течение воды в коде шейдеров. Материал листвы остался процедурным. Цветение и иней управляются [сезонным шейдером](../valley/scenery.gdshader).

Для V9.3 Codex изменил [модель коня и движение](../tools/art/horse.py), [посадку всадника](../tools/art/warrior.py) и экспортировал `riders.glb` и `champion.glb` из Blender 5.3.0. [Происхождение и фазы галопа](ART_DIRECTION.md#жекпе-жек). Изображения и записи движений извне в эти модели не входят. Для страницы караванных путей создан знак охраны в авторском шрифте [Steppe Marks](../tools/art/symbols.py) с помощью Codex. Глиф и код построены из координат проекта.

## Условия использования

Для иллюстраций игры использованы описания проекта без фотографий, изобразительных референсов и чужих персонажей. Вертикальная обложка магазина и панорама библиотеки опираются на созданный для проекта горизонтальный оригинал. Договорные условия для результата определяются типом учётной записи. См. [условия OpenAI для частных пользователей вне ЕЭЗ](https://openai.com/policies/row-terms-of-use/) и [соглашение о сервисах, раздел 4](https://openai.com/policies/services-agreement/). В отношениях с OpenAI клиент получает права на результат в пределах применимого права. Это не гарантия исключительности или правовой охраны. Включение в пакет проверяет правообладатель. Для этих иллюстраций нет внешних графических источников с лицензией CC0. Сведения об ИИ указываются в титрах и в анкете.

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

## Иллюстрации летописи и похода

Проект Great Steppe, встроенный OpenAI image_gen в Codex, 23.12.2026. Получены три отдельных исходных атласа размером 1536×1024. Использованы без изменения файла. Рамки [задаются при показе](../valley/paintings.gd). В легендах важны тип местности, облик города и сюжет события. Это художественная интерпретация. [Стенд с 12 миниатюрами](../screenshots/v800-paintings-panoramas.png) составлен только в сценарии проверки и не входит в игру. [Протокол на четырёх разрешениях](qa/v800-paintings.txt).

## horizons

[Два пути победы и потеря последней стоянки](../valley/art/horizons.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: one production atlas of THREE ultrawide painted historical landscapes stacked vertically, for the epilogue of an original historical strategy game. Overall image is landscape 3:2. Fill EXACTLY the top third, middle third and bottom third with three separate horizontal paintings of equal height. Each of the three banners is 4.5 times wider than tall, no margins, no frame, no writing, no gutters. Full bleed. Crisp straight horizontal cuts. No dividing ornaments.
Scene: the lands on the Chu river and Syr Darya in 15th-century Central Asia. Rich handpainted gouache and thin oils, compelling naturalistic painterly detail, fine lively brushwork, believable scale. Strong desaturated dark turquoise shadows and ochre highlights, cool blue-grey distances, atmospheric light, sparing vermilion. Each reads at tiny size. Horizon through middle of EACH strip. Leave outermost edges quiet; concentrate the main subject in the middle-right (65–80% across frame), vertically centered in each strip. On the left there will be an in-game dark fade overlay later, keep this area interesting but subdued.
TOP STRIP, the Oath. Clear summer morning, golden light raking a rolling sea of feathergrass stretching to blue snowy Tian Shan, bright distant winding river. At 70% across, a nomadic camp of three round ivory felt yurts with low domed roofs, rust patterned bands, a tall spear bearing a turquoise pennant, a few mounted Kazakh men and loose horses in profile on the grass. A hopeful sense of peace.
MIDDLE STRIP, Caravan City. Radiant apricot late afternoon glancing across a fortified Silk Road city. Focal cluster two restrained turquoise tiled domes and monumental rectangular baked adobe iwan with deep blue tile accents behind crenellated crumbling buff mudbrick walls with circular towers and dark open gateway at 70% across. Small line of laden two-hump Bactrian camels led by a trader crossing raked dusty light in front. Flat-roofed houses beyond. Hazy mountains behind.
BOTTOM STRIP, the Lost Pass. A brooding blue hour high in a snowy rocky pass. Vast sombre craggy peaks, restless low silver clouds, an icy stream winding through dark firs and boulders. One lonely rider on a dark horse riding home on a trail on a nearer ridge at 70% across, seen in silhouette against a narrow sliver of cold pink sunset in the mist. Desolate but beautiful.
No text, watermarks, titles or logos. No photos, CGI, fantasy, East Asian pagodas, European castles, modern objects or modern flags. No giant close-ups. All three scenes must occupy the full width from left to right edge. Each appears ONCE.
```

## fronts

[Степное поле, осада и горный проход](../valley/art/fronts.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: one production atlas of THREE very wide painted battle panoramas stacked vertically for an original historical PC strategy game. Overall canvas landscape aspect ratio 3:2. Fill EXACTLY the top third, middle third and bottom third with three separate horizontal paintings of equal height. Each strip is 4.5 times wider than tall, no margins, no frame or lettering. Full bleed. Clean straight horizontal cuts. No dividing ornaments.
Art: narrative military history illustrations of the 15th-century Central Asian steppe. Meticulously hand-painted gouache and thin oil, naturalistic horses, historically plausible materials, air and light, confident brushwork. Refined palette of bronze and ochre catching light against cool smoky blue and dark teal shadows, vermilion accents, silhouettes and expressive atmosphere. The LEFT third of each strip quieter with only distant landscape, ranks, sky or dust. Place main, immediately readable focal subjects around 70% across each strip (slightly to the right of center), in the inner two-thirds vertically of each strip. No foreground subject clipped by the horizontal cut.
TOP STRIP: Warm late afternoon of a cavalry charge across rolling golden steppe. Panoramic side view with dust trails behind. On the right two separated dark bay horses gallop to the right, mid-distance, showing their full bodies, each with a Kazakh cavalryman in a conical helm and mail and a short deep red or peacock blue kaftan. One lance angled up with a crimson pennon. Tiny host of horsemen rushing out of dust in background. No weapons held toward the viewer or closeup faces.
MIDDLE STRIP: Siege at dusk. Seen slightly from behind a line of helmeted soldiers and round leather shields, tall spears and a deep turquoise flag in foreground on the middle left. The focus on the right a massive Central Asian earth-brick gate flanked by round towers, crenellated city walls in raking amber sunlight, arched entrance and small turquoise tiled dome beyond. Rising orange sparks, hints of smoke from braziers. Strong dark silhouettes.
BOTTOM STRIP: Mountain ambush in daylight. On the right a rank of Turkic steppe archers in conical iron helmets and mail with simple teal and umber cloth coats in profile on a rocky outcrop looking down into the valley to the left. One of them raising a short reflex bow. Blue-grey crags, frost, a deep gorge with an opposing line of tiny mounted soldiers. Cool desaturated morning mist, dramatic shafts of silver light, small ochre pennant.
No text, numerals, interface, borders, signatures, brands, modern flags, modern equipment, firearms, European medieval castles, samurai, fantasy, horns, monsters, blood, corpses or visible injuries. Three distinct bands all the way across.
```

## dispatches

[Караван, пастбище, очаг, совет, город, дозор](../valley/art/dispatches.png). Встроенный инструмент, исходный запрос без изображений.

```text
Use case: stylized-concept
Asset type: ONE production texture atlas for narrative event cards in an original historical strategy game. Strict 2 columns by 3 rows, SIX separate rectangular paintings. Output landscape canvas 3:2. Each tile is an ultra-wide panorama (width:height 2.25), all exactly equal size, aligned in a clean grid, flush straight cuts at center and thirds. No frame, no spacing, no text whatsoever.
Art direction: Fifteenth-century Central Asia, Kazakh steppe, Chu valley and cities of the Silk Road. Rich, subtle gouache and oil paintings with fine naturalistic detail. A physical world of weathered felt, carved wood, leather, hand-dyed cloth, subtle ornament. Cinematic compositions with dramatic shafts of warm sun or firelight through cool shadows, deep blue-grey, petrol teal, iron red, golden ochre. Small readable silhouettes of fictional Kazakh and Central Asian adults, faces in profile, dignified everyday clothing. Concentrate one instantly legible action at the center of each tile. Fill the entire canvas.
ROW ONE LEFT — merchants loading rolled crimson and turquoise textiles on two shaggy brown two-humped Bactrian camels beside a shallow river crossing, a plank bridge and snowy peaks reflecting in the water behind in early golden sunlight.
ROW ONE RIGHT — bright pastoral meadow rippling with tall golden late summer grasses. An adult woman in a white head cloth and blue coat stands with her long staff in profile, watching a small flock of fat-tailed sheep by reeds and a stream; a distant cream yurt, rolling hills on the horizon.
ROW TWO LEFT — indoors at night in a Kazakh felt yurt, warm domestic scene, glowing embers under a big black cauldron over a fire, a woman in a red dress with ivory headscarf in profile tending supper, hearth light on the curved timber lattice, shadows and woven rugs.
ROW TWO RIGHT — formal council, seen across the shoulders of two elders in fur-trimmed hats, a dignified middle-aged Kazakh envoy in a teal brocade robe and fur-edged cap offers a rolled letter tied with a red cord. Tall embroidered ceremonial banner; sunny steppe camp outside.
ROW THREE LEFT — a street of a medieval Central Asian craft district, rough ochre mudbrick walls, deep arched gateway framed with patterned blue tiles, flowing canal with a large wooden water wheel in foreground, a craftsman carrying a basket. Afternoon light.
ROW THREE RIGHT — cold snowy evening on a dangerous mountain pass, two horsemen wearing conical helmets and heavy brown and blue cloaks, one carries a burning torch, snow-capped rocky cliffs, pines, violet storm clouds; a tiny string of riders receding in the distance.
Keep the scenes separate. No lettering, captions, interface, logos, signature, modern articles, modern flags, exotic fantasy, pagodas, miniskirts, firearms or other anachronisms. Exactly SIX distinct panels, straight uninterrupted edges.
```


## Оформление магазина

Три картины подготовлены для Great Steppe через встроенный OpenAI image_gen, 23.12.2026. Это вымышленный всадник. Оригиналы сохранены без изменений. Они предназначены для обложек Steam и отделены от скриншотов, ролика и поставляемых файлов игры. Условия для изображений указаны выше. [Макет](../tools/art/store.gd) использует логотип и печать из самой игры. Сведения об использовании ИИ в рекламных материалах следует также включить в анкету.

### Горизонтальная композиция

[Оригинал rider.png](steam/art/rider.png), 1672 × 941, SHA-256 `442A24BE9929A4C06D81844A683DA0D13C3A0B4CCEFB8EBFF51C81B09161B1D7`. Только текстовый запрос.

```text
Original horizontal key art painted for the storefront of a serious historical PC strategy game about the Kazakh Khanate c. 1465. A standalone, full-bleed landscape illustration, WIDE horizontal 16:9. No lettering or branding of any kind. No game UI. No frame.

THE SUBJECT — a young Kazakh leader of a nomadic migration, Seen close, in dignified left-facing profile near the RIGHT SIDE of the wide image. Noble, intelligent and weathered central Asian face, high cheekbones, short dark separated moustache and a wisp of beard. Strong quiet expression looking across his land. A compact dark sable-brimmed hat with a pointed oxblood fabric crown; the russet light picks out individual hairs. Fine dark teal caftan with understated ochre woven trim and an ivory shearling collar, real small iron lamellae at the shoulders. An old red-orange silk cloak from his shoulders streams off the right edge. He sits on a powerful dun horse, the horse also facing left. Sculptural believable anatomy, simple historic dark leather bridle, a circular brass cheek rosette. The horse's neck and expressive head, slightly darker than the golden background, form one bold silhouette with the rider. His anatomically correct hand closes gently over the reins. The portrait and the horse are so near that both are naturally cropped by the bottom edge, horse's head in the lower centre-right. Light strikes from the left. No sword flourishes, no weapons in hand.

COMPOSITION designed for readability. His face at 76% across, 29% down; his figure fills the right third, the face quite large. The horse's head is at 60% across. A luminous ivory sky and wind-lit clouds behind his profile. Below at middle distance a winding river threads among warm rolling yellow-gold grassy plains, a handful of round felt yurts and a tiny camel train. Indigo mountains of the Tian Shan beyond. The entire LEFT 45 percent should be in deep PETROL BLUE shadow, strongly graded into very dark teal with large broad simple shapes of a dark foreground hill, deep cool clouds at left, quiet compact negative space for a separate logo. No focal points or people there. Do not split or frame the picture. No panels, labels or type.

STYLE — an exceptional hand-painted historical adventure cover, fine realism built with confident strokes of opaque gouache and thin oils, visible sable brush direction in wind and dust and cloth. Detailed, sculpted, lifelike face and horse tack and bold simple silhouettes at distance. Edge-light and golden airborne dust; the darkest masses are midnight teal. Rich, restrained, premium. Credible late 15th-century steppe material culture. Absolutely no fantasy, no elaborate armour, no artificial lens flare, no photo, no watermark, no letters or words.
```

### Вертикальная композиция

[Оригинал watch.png](steam/art/watch.png), 1024 × 1536, SHA-256 `75B74D1FC2BCCF7116EFA7591FA6EA4CFCCF7A4C453F5D969A6B6D245AF5404E`. Единственный графический материал на входе — [rider.png](steam/art/rider.png).

```text
Create the matching VERTICAL key art poster of the same historical strategy game as this reference, preserving the SAME young Kazakh leader and richly painted portrait, same dark teal, gold and russet palette and distant summer steppe with snowy mountains, small iron lamellar armour, cinematic warm light, and traditional dun horse tack. Strong 2:3 PORTRAIT format. A single illustration only, no lettering, no branding. Re-compose with the leader in three-quarter left profile with a quiet determined expression, eye and nose 62% across and 24% down, taking up much of the upper right half. His full fur-trimmed pointed hat should be present, well inside the composition. His red-orange cloak flies to the right. His dun horse, with a thin dark leather bridle and round engraved brass rosette, proud and looking left, frames the middle left around 43 percent down. The top 58% contains the subject and distant golden sunlit steppe with mountains and clouds behind him. The lower 42% is very deep near-black blue-green shadow with quiet indistinct sweeping forms of horse and richly draped cloak in shadow merging; keep plain and dark for a separate game title. Aim for authentic anatomy of a steppe horse and rider. Thin oil and opaque gouache narrative illustration, masterly brushwork, dramatic high contrast on the silhouette and fine facial and textile detail exactly like the reference. No text anywhere, no framing, no decorative borders, no watermarks, no typography, no letters.
```

### Панорама библиотеки

[Оригинал panorama.png](steam/art/panorama.png), 2206 × 713, SHA-256 `06325FCA499D6E53C539ABFC1A6E148BA266048E10005E8312E7737F70FD7FC9`. Только [rider.png](steam/art/rider.png) на входе. В макете библиотеки картина занимает окно 3840 × 1240. Логотип поставляется отдельно.

```text
Paint a new very wide horizontal panorama, 3.1:1, for the Steam library background of the same historical game. Refer to the supplied art for the young Kazakh khan's features, red russet fur hat and cloak, small iron lamellar shoulder plates over dark teal, dun steppe horse and simple leather and brass bridle, palette and beautiful brushwork. Recompose everything for an extremely wide image.

CRITICAL COMPOSITION. The khan is now central. Put his eye EXACTLY at the centre of the painting (50% across and 47% down). His face from brow to chin should be only one sixth of the total picture height. Allow ample turbulent sky and distant mountain ridges above his hat and to both sides. He faces three-quarter LEFT, thoughtful steady expression, rim-lit against an opening in the clouds. The dark mane and eye of his dun horse reach up from the bottom slightly to the left of the rider. His streaming red cloak unfurls across the lower centre toward the right. Luminous golden light at the centre, dark tones towards the edges. On the far right in the sunlit distance, a small procession of mounted companions follows the crest of a grassland ridge. On the left, far below, a thread of turquoise river winding through a pitched yurt camp in the sun, bands of shadow across vast tawny steppe grass, distant snowy peaks of the Tian Shan. Leave the bottom left third very dark in deep teal, natural indistinct foreground hillside for a separately positioned title. Layered depth and enormous scale. Credible anatomy, late 15th-century steppe culture, hand-painted grounded realism, opaque gouache and thin oil on textured paper with fine controlled strokes. Paint every edge of the frame. One illustration only. No text, no lettering, no logo, no frame, no black bars, no graphics or interface, no fantasy.
```


## Игровая запись и комплект для проверки

23 декабря 2026. [Ролик и галерея](steam/GAMEPLAY.md) получены в Godot из игрового пакета с уже описанными выше иллюстрациями, моделями, текстом, музыкой и звуками. Маршруты съёмки, сценарий ввода, программный монтаж, сведение, проверки, тексты для магазина и инструкция для проверяющего сделаны с участием Codex. Дополнительные иллюстрации, синтетическая речь или сгенерированные промежуточные кадры для ролика не применялись. [Источники и контрольные суммы](qa/v930-media.json).

<a id="dignitaries"></a>
## V9.8 · Правители и главы земель

23 декабря 2026. Встроенный OpenAI image_gen создал четыре прозрачных листа по четыре фигуры. Первый опирается на нашу иллюстрацию `valley/art/batyrs.png`, следующие три используют первый лист для согласованности масштаба и манеры. Образы персонажей вымышлены и не претендуют на портретную точность. Мы не использовали изображения из других игр или фотографии людей. Применимы условия OpenAI, перечисленные в [реестре](asset-manifest.json). Силуэт и медальон в игре используют один исходник. Кадры нарезаются при отображении в Godot. [Проверки PNG](qa/v980-art.json).

К предгенерированному контенту этой версии также относятся созданные с участием Codex тексты реплик, подсказок, правил кампании и интерфейса. В самой игре генерации или сетевого запроса нет. Для анкеты Steam учитывать эти иллюстрации и тексты вместе с ранее указанными материалами.

### Запросы к генератору

`valley/art/sovereigns.png` · `31f1f831-aa0c-4d3a-9605-b56ccfa96762`

```text
Produce one polished in-game character atlas PNG for Great Steppe 1465, an original serious historical strategy game. LANDSCAPE canvas 3:2. ONE ROW of EXACTLY FOUR isolated adult fictional historical figures on genuine TRANSPARENT ALPHA, no background, floor, ground shadow, framing, decorations, grid, letters, panorama or captions at all. Each is a FULL LENGTH head-to-toe standing portrait, boots visible, tips of hats visible, natural believable adult anatomy, approximately 7.5 heads tall. Equal size about 90% of canvas height. Four independent equally wide tile areas, one whole character in each with a CLEAR TRANSPARENT GAP at every quarter. The vertical center axes of the figures are at x=12.5%, 37.5%, 62.5%, 87.5%. Strictly no overlap. Narrow stance, empty space either side. Neutral three-quarter poses turned slightly towards viewer's RIGHT, calm, dignified and imposing, each with a distinct natural gesture, hands resting at belt or clasped. Match the supplied game's own facial portraits in skin rendering, warmth, costume language and fine naturalistic gouache technique, sunlight on the left and petrol shadows. These are new full-body figures, NOT a grid of head shots. Beautiful museum quality hand painted naturalism, complex folded fabrics, selective embroidery, edge highlights, dramatic life-like readable eyes, bright details of the face, polished leather boots, tasteful textured materials. Nomadic Central Asia and the Silk Road, 1465, no weapons extending sideways, no fantasy, no modern, no pets, no scenery. Four distinct invented types, from left to right: 1. A lean, strong, fifty-five year old Kazakh khan, black beard silver at the sides, black fur-brimmed tall pointed ivory hat with a small gold boss, sweeping deep jade riding caftan with small gold steppe ornaments lined in pale brown fur, gold plaque belt. Resting one hand on the pommel of his sheathed sabre. 2. An urbane Chagatai ruler with broad cheekbones, short dark beard, very tall white folded turban, dark cobalt and lapis robe, fine golden belt. Holding a closed wine-red manuscript in both hands. 3. A formidable elderly, stocky steppe khan, heavy fur-trimmed crimson riding coat, muted amber silk undercoat, conical red velvet hat with wide sable brim, distinguished long white beard, arms folded. 4. Merchant governor, like the red-bearded older man in cream turban on the middle right of the reference, rust russet patterned robe over ivory linen, a sealed letter in his hand.
```

`valley/art/governors.png` · `4208683f-6fdb-41ae-8adf-0fdf408ccb4a`

```text
Produce one polished in-game character atlas PNG for Great Steppe 1465, an original serious historical strategy game. LANDSCAPE canvas 3:2. ONE ROW of EXACTLY FOUR isolated adult fictional historical figures on genuine TRANSPARENT ALPHA, no background, floor, ground shadow, framing, decorations, grid, letters, panorama or captions at all. Each is a FULL LENGTH head-to-toe standing portrait, boots visible, tips of hats visible, natural believable adult anatomy, approximately 7.5 heads tall. Equal size about 90% of canvas height. Four independent equally wide tile areas, one whole character in each with a CLEAR TRANSPARENT GAP at every quarter. The vertical center axes of the figures are at x=12.5%, 37.5%, 62.5%, 87.5%. Strictly no overlap. Narrow stance, empty space either side. Neutral three-quarter poses turned slightly towards viewer's RIGHT, calm, dignified and imposing, each with a distinct natural gesture, hands resting at belt or clasped. Match the supplied game's own standing atlas in skin rendering, warmth, costume language and fine naturalistic gouache technique, sunlight on the left and petrol shadows. These are new full-body figures, NOT a grid of head shots. Beautiful museum quality hand painted naturalism, complex folded fabrics, selective embroidery, edge highlights, dramatic life-like readable eyes, bright details of the face, polished leather boots, tasteful textured materials. Nomadic Central Asia and the Silk Road, 1465, no weapons extending sideways, no fantasy, no modern, no pets, no scenery. Use the reference only for style and exact placement, not for character designs. Keep all four figures separated, BLANK MARGIN on both sides of every figure. Four new city governors. Left to right: 1. Portly full black bearded man aged 50 in rich lapis turban and blue silk robe edged in silver thread with an amber sash, fingers clasped. 2. Attentive, lean man aged 40 wearing a brown embroidered skullcap, dark short moustache and a light moss coat over ivory linen, one hand at his heart, red leather belt. 3. Stern aging man in cream turban with a thick white beard and red collar, dark claret scholar's patterned robe, a parchment in one hand. 4. Dark bearded man aged 36 in madder-red turban and a shimmering ochre robe with arabesque ornament over a rich peacock blue shirt, holding a tiny brass inkwell.
```

`valley/art/families.png` · `e79cd624-3c74-48aa-9399-ae68ca836042`

```text
Produce one polished in-game character atlas PNG for Great Steppe 1465, an original serious historical strategy game. LANDSCAPE canvas 3:2. ONE ROW of EXACTLY FOUR isolated adult fictional historical figures on genuine TRANSPARENT ALPHA, no background, floor, ground shadow, framing, decorations, grid, letters, panorama or captions at all. Each is a FULL LENGTH head-to-toe standing portrait, boots visible, tips of hats visible, natural believable adult anatomy, approximately 7.5 heads tall. Equal size about 90% of canvas height. Four independent equally wide tile areas, one whole character in each with a CLEAR TRANSPARENT GAP at every quarter. The vertical center axes of the figures are at x=12.5%, 37.5%, 62.5%, 87.5%. Strictly no overlap. Narrow stance, empty space either side. Neutral three-quarter poses turned slightly towards viewer's RIGHT, calm, dignified and imposing, each with a distinct natural gesture, hands resting at belt or clasped. Match the supplied game's own standing atlas in skin rendering, warmth, costume language and fine naturalistic gouache technique, sunlight on the left and petrol shadows. These are new full-body figures, NOT a grid of head shots. Beautiful museum quality hand painted naturalism, complex folded fabrics, selective embroidery, edge highlights, dramatic life-like readable eyes, bright details of the face, polished leather boots, tasteful textured materials. Nomadic Central Asia and the Silk Road, 1465, no weapons extending sideways, no fantasy, no modern, no pets, no scenery. Use the reference only for style and exact placement, not for character designs. Keep all four figures separated, BLANK MARGIN on both sides of every figure. Four NEW adult people. From left to right: 1. A wiry male city merchant governor aged 35 with amber eyes and thin beard in white felt merchant's hat, deep sapphire caftan over slate silk pants, counting wooden prayer beads. 2. A proud commanding Kazakh WOMAN clan leader aged 43 with high cheekbones, in a blue embroidered fur-trimmed conical hat with a small white veil at back and gold drop earrings, elegant crimson riding coat over long silk dress, black boot tips visible. 3. A burly older Kazakh man with grey beard in an ochre sheepskin hat, thick tawny cloak, clasping a black leather riding whip rolled in his hand. 4. A slender astute male Kazakh nobleman with a fine black moustache in an upturned blue felt hat and a cobalt patterned coat over wine red breeches. Hands on his belt.
```

`valley/art/elders.png` · `2c007417-298f-4558-9d1f-2b8ac2b68d70`

```text
Produce one polished in-game character atlas PNG for Great Steppe 1465, an original serious historical strategy game. LANDSCAPE canvas 3:2. ONE ROW of EXACTLY FOUR isolated adult fictional historical figures on genuine TRANSPARENT ALPHA, no background, floor, ground shadow, framing, decorations, grid, letters, panorama or captions at all. Each is a FULL LENGTH head-to-toe standing portrait, boots visible, tips of hats visible, natural believable adult anatomy, approximately 7.5 heads tall. Equal size about 90% of canvas height. Four independent equally wide tile areas, one whole character in each with a CLEAR TRANSPARENT GAP at every quarter. The vertical center axes of the figures are at x=12.5%, 37.5%, 62.5%, 87.5%. Strictly no overlap. Narrow stance, empty space either side. Neutral three-quarter poses turned slightly towards viewer's RIGHT, calm, dignified and imposing, each with a distinct natural gesture, hands resting at belt or clasped. Match the supplied game's own standing atlas in skin rendering, warmth, costume language and fine naturalistic gouache technique, sunlight on the left and petrol shadows. These are new full-body figures, NOT a grid of head shots. Beautiful museum quality hand painted naturalism, complex folded fabrics, selective embroidery, edge highlights, dramatic life-like readable eyes, bright details of the face, polished leather boots, tasteful textured materials. Nomadic Central Asia and the Silk Road, 1465, no weapons extending sideways, no fantasy, no modern, no pets, no scenery. Use the reference only for style and exact placement, not for character designs. Keep all four figures separated, BLANK MARGIN on both sides of every figure. Four NEW distinct tribal chiefs from left to right: 1. A vigorous broad-faced Kazakh man with chestnut beard in a low brown leather riding cap and embroidered red riding caftan, warm ochre sash, clasping leather gloves. 2. A wise white-haired elder with prominent cheekbones in a dark fur hat with blue silk peak and indigo fur lined robe with embroidered edges, leaning on a straight and narrow brown staff. 3. A jovial bearded man wearing a grey felt hat and a pine green wool cloak over a faded ochre riding outfit. 4. A powerfully built grey-bearded man wearing a dark red fur hat with a gold disc, deep burgundy gilded armor of leather over a blue silk riding coat, confident and imposing, one hand closed on his belt.
```

<a id="responses"></a>
### V9.8 · Реакции на договор, 23 декабря 2026

Для 16 собеседников подготовлены 32 статичные иллюстрации в двух позах. При подписании рука у сердца, при отказе поднята ладонь. Для каждой группы использован свой [исходный лист игры](#dignitaries). Редактирование в OpenAI image_gen. Состав лиц, названия и позы служат игровыми образами. Игроку не требуется подключение к сервису. Голоса не синтезировались. Те же условия использования и проверки владельцем, что для исходных портретов. [Манифест](asset-manifest.json) содержит ссылку на исходник, уникальный номер, размер и контрольную сумму каждого файла.

[Проверка формата и прозрачности](qa/v980-reactions.json) · [Согласие в Godot](qa/v980-consent.png) · [Отказ в Godot](qa/v980-refusal.png). Два исходных варианта с полупрозрачным фоном отклонены. Исходные PNG используются без ретуши. Границы каждого кадра задаёт `valley/dignitaries.gd`.

| Файл в valley/art | Идентификатор генерации |
|---|---|
| `sovereigns-consent.png` | `9968c6af-926e-4d7e-a9d6-d3be2ddb73b1` |
| `governors-consent.png` | `6e05656a-fb27-44fe-a6e9-4a2d81a1f002` |
| `families-consent.png` | `c0975749-17f4-4941-b5e2-e179538fdcaf` |
| `elders-consent.png` | `69ad718c-7864-440a-9a78-2e41f153ca0c` |
| `sovereigns-refusal.png` | `f7cf2b9e-3123-44bf-97d3-dfe0735eed5d` |
| `governors-refusal.png` | `a49fc3a7-7c81-4615-9ee1-feecb6e48ec0` |
| `families-refusal.png` | `083781a1-36d5-4699-b114-db7e59e19e8b` |
| `elders-refusal.png` | `91bc7df2-50f0-42cd-a17c-fe0485c2d9ea` |

Запросы на английском. Для каждого изображения к общему тексту добавлен один из двух вариантов. Уточнение о прозрачности применялось при повторной генерации `elders-consent` и `families-refusal`.

```text
Edit the supplied original transparent 3:2 landscape fantasy-historical strategy game sprite sheet of four fictional adult leaders. Preserve their identities, facial structures and hair, exact costume designs, colors, relative size, height, order, natural anatomy and superb painterly realistic detail of the source. Keep the four full-body figures in the original positions with the same light, isolated from each other, in a SINGLE horizontal row. Four EQUAL-width tiles separated by clear uninterrupted vertical transparent gaps. Maintain fully transparent RGBA background, no shadows on a floor, no letters or frame. The four vertical axes are 12.5%,37.5%,62.5%,87.5%. Leave a little more air around the edges: all tips of hats, robes and both feet within frame, leaders occupy about 94 percent of image height. No touching between figures, fitted gesture without elbows extending into adjacent tile. All turn to viewer's RIGHT.

Create the DIPLOMATIC AGREEMENT version. In EACH of the four a soft dignified smile with warm eyes and a courteous small nod of acceptance. Subtly lower each chin. Make an obvious change in body language for all four. Each places their RIGHT hand flat on their own heart in a formal gesture of respect. Their other hand hangs naturally or still holds the original object at belt level. Show believable relaxed fingers, each hand distinct and anatomically accurate, all objects properly supported. Preserve the weight, detailing, texture, embroidery and drape of all garments. No exaggerated emotion. The gestures must clearly read at game scale.

Create the REJECTION version. In EACH of the four a stern frown, brows slightly furrowed, lips pressed, chin slightly raised. Each leader raises one hand at shoulder height, vertical palm held forward in a concise but unmistakable gesture of refusal or dismissal to a person off-screen near the viewer, five natural fingers visible, hand kept close to body and clear of face. Keep their expression human and dignified with no caricature. Their other hand holds any original small object naturally at belt level or hangs calmly at their side. Keep all hands human and anatomic, separated. The gestures must clearly read at game scale.

CRUCIAL EXPORT REQUIREMENT. All empty pixels between figures, above, around, and below must be real clear alpha zero. Each figure floats freely as a transparent sticker. No background color, no haze, no gray, no checkerboard, no vignette, no landscape, no studio, no gradient, no backlight or glow. Render the isolated figures on a fully transparent plain canvas.
```

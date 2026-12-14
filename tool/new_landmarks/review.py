"""Hand review of the added landmarks: categories and everyday names -> review.json.

ATTRS lists, per category set, the row numbers (order of all_landmarks.json) it
applies to. RENAME replaces UNESCO list titles with the name people use.
"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

ATTRS = {
 'Modern History': '1 42 133 136 142 216 388 389 464 604 608',
 'Modern History,Island': '0', 'Modern History,Museum': '230 243 473', 'Modern History,Tomb': '294',
 'Modern History,Archaeological Site': '221', 'Museum,Modern History': '246',
 'Islamic': '2 144 259 428', 'Tomb,Islamic': '40 264', 'Tomb,Modern History': '44 622',
 'Tomb,Archaeological Site': '229', 'Tomb,Christian': '606 623', 'Tomb': '459',
 'Hindu': '3 80 266 267 285 432 436 601', 'Hindu,Ancient Site': '79 83 452 453',
 'Other Religion': '4 43 268 273 274 433',
 'Buddhist': '227 228 231 271 276 278 299 300 435 437 443 446 447 474',
 'Buddhist,Cave': '444', 'Ancient Site,Buddhist': '120',
 'Christian': '37 75 118 119 155 156 212 217 239 245 248 253 254 283 295 387 390 400 403 418 419 430 442 451 462 465 466 468 470',
 'Castle,Christian': '416', 'Island,Christian': '22 237', 'Archaeological Site,Christian': '429',
 'Ancient Site': '5 41 76 77 78 84 143 146 206 208 219 223 232 233 240 244 255 261 279 407 411 415 426 431',
 'Ancient Site,Tomb': '145', 'Ancient Site,Unique Landscape': '409', 'Tower,Ancient Site': '238',
 'Archaeological Site': '82 209 250 252 260 263 275 281 284 286 288 402 420 421 457 472 609',
 'Archaeological Site,Cave': '139', 'Archaeological Site,Palace': '410', 'Archaeological Site,Museum': '270',
 'Castle': '39 81 148 242 262 280 292 298 386 394 398 399 401 414 423 425 441 463 467 610 621',
 'Gate,Castle': '277',
 'Palace': '391 393 412 417 422 434 445 449 450 460 461', 'Palace,Garden': '469', 'Palace,University': '424',
 'Museum': '134 140 210 213 214 215 222 234 236 241 247 249 256 289 384 397 454 607',
 'Museum,Garden': '38', 'Museum,Modern Architecture': '383 439 455', 'Garden,Modern History': '440',
 'Modern Architecture': '137 153 224 226 235 297 382 385',
 'Cave,Modern Architecture': '408', 'Statue': '218 396',
 'Bridge': '138 211 251 272 392 438', 'Bridge,Modern History': '220',
 'Historical Square': '225', 'Harbor,Traditional Village': '257', 'University': '269',
 'Old Town': '135 207 258 282 287 290 291 296 395 404 405 406 448 602 605 620',
 'Traditional Village': '152 293 413 427 458 619', 'Traditional Village,Archaeological Site': '456',
 'Mountain': '11 16 18 33 52 60 61 99 108 125 162 165 166 176 181 189 190 195 201 301 309 314 320 330 331 332 337 342 '
             '354 355 356 365 478 483 508 514 526 528 542 552 555 582 590 596 611',
 'Mountain,Buddhist': '150 559', 'Mountain,Other Religion': '151',
 'Volcano': '27 36 45 58 88 90 167 197 311 321 323 347 360 485 494 501 564 575 589',
 'Desert,Volcano': '492', 'Island,Volcano': '521', 'Island,Buddhist': '560', 'Island,Modern History': '471',
 'Island': '26 47 54 56 57 85 92 104 109 159 198 202 315 341 364 370 372 378 380 490 493 498 510 511 513 522 523 '
           '529 538 540 549 568 576 580 581 584 593 598',
 'Lake': '14 19 28 74 111 129 160 163 164 174 180 182 185 187 192 265 304 308 317 345 350 351 368 369 374 375 520 '
         '543 550 551 554 556 558 561 562 565 566 583 587 588 595',
 'River': '12 516 627',
 'Sea': '62 72 86 183 194 205 306 325 333 352 376 381 504 546 592 613 616 617',
 'Canyon': '17 34 50 64 68 96 103 128 132 191 316 319 477 503 505 507 517 535 600',
 'Falls': '51 66 200 336 491 532 548 586 624',
 'Cave': '102 324 340 480 515 537 539 597', 'Cave,Jungle': '13',
 'Desert': '9 65 123 126 130 169 186 302 344 361 502 567 625', 'Desert,Archaeological Site': '23',
 'Geothermal': '343 349 359', 'Glacier': '116 322 500', 'Beach': '46 497 603', 'Beach,Jungle': '31',
 'Jungle': '48 70 71 73 98 107 113 114 131 313 328 348 366 488 489 531 533 536 553 577 578 618',
 'Unique Landscape': '6 7 8 10 15 20 21 24 25 29 30 32 35 49 53 55 59 63 67 69 87 89 91 93 94 95 97 100 101 105 106 110 '
                     '112 115 117 121 122 124 127 141 147 149 154 157 158 161 168 170 171 172 173 175 177 178 179 184 '
                     '188 193 196 199 203 204 303 305 307 310 312 318 326 327 329 334 335 338 339 346 353 357 358 362 '
                     '363 367 371 373 377 379 475 476 479 481 482 484 486 487 495 496 499 506 509 512 518 519 524 525 '
                     '527 530 534 541 544 545 547 557 563 569 570 571 572 573 574 579 585 591 594 599 612 614 615 626',
}

RENAME = {
 0: 'Bikini Atoll', 11: 'Alishan', 49: 'Monarch Butterfly Reserve', 87: 'Doubtful Sound', 133: 'Sachsenhausen Memorial',
 151: 'Wudang Mountains', 165: 'Drakensberg', 171: 'Redwood National Park', 173: 'Trang An', 184: 'Jurassic Coast',
 186: 'Wadi Al-Hitan', 202: 'Palau Rock Islands', 205: 'Tubbataha Reefs', 208: 'Temple of Apollo Epicurius', 209: 'Kujataa',
 212: "Grundtvig's Church", 218: 'Endless Column', 223: 'Puʻuhonua o Hōnaunau', 248: "King's College Chapel, Cambridge",
 250: 'Ashur', 270: 'Sangiran', 281: 'Stone Spheres of Costa Rica', 283: 'Painted Churches of Troodos', 284: 'Ban Chiang',
 288: 'Kuk Swamp', 292: "Château d'If", 307: 'Cape Reinga', 322: 'Glacier Bay National Park', 355: 'Mount Sanqing',
 365: 'Tajik National Park', 373: 'Madeira Laurel Forest', 376: 'Mosquito Bay', 379: 'Getbol',
 398: 'Ho Dynasty Citadel', 412: 'Royal Palace of La Granja', 420: 'Budj Bim', 421: 'Murujuga',
 424: 'Chernivtsi University', 448: 'Telč Old Town', 451: 'Zelená Hora Pilgrimage Church', 457: 'Writing-on-Stone Provincial Park',
 472: 'Gochang Dolmens', 492: 'El Pinacate', 512: 'High Coast', 524: 'Hyrcanian Forests', 531: 'Gondwana Rainforests',
 533: 'Río Plátano', 553: 'Colchic Rainforests', 567: 'Khor Al Adaid', 584: 'Phoenix Islands',
 609: 'Jingdezhen Imperial Kiln',
 120: 'Phimai',
 285: 'Phanom Rung',
 286: 'Si Thep',
 275: 'Sannai-Maruyama',
 534: 'Dana Reserve',
 431: 'Selinunte',
 592: 'Apo Reef',
 454: 'Green Gables',
 312: 'Lena Pillars',
 221: 'Jamestown',
 1: 'Gettysburg Battlefield',
 196: 'Maasai Mara',
 389: 'Walhalla',
 346: 'Valley of Flowers',
 375: 'Masurian Lakes',
 510: 'Rennell Island',
 244: 'Callanish Stones',
 117: 'Suncheon Bay',
 335: 'Blue Eye, Albania',
 461: 'Queluz Palace',
 157: 'South Pole',
 489: 'Danum Valley',
 291: 'Zamość Old Town',
 562: 'Ounianga Lakes',
 342: 'Rwenzori Mountains',
 149: 'Yuanyang Rice Terraces',
 449: 'Lednice Castle',
 623: 'Pécs Early Christian Tombs',
 82: 'Xanadu',
 509: 'Djoudj Bird Sanctuary',
 356: 'Wuyi Mountains',
 328: 'Vallée de Mai',
 552: 'Blue Mountains, Jamaica',
 198: 'Cocos Island',
 5: 'Dujiangyan',
}

# UNESCO bundles of scattered places, not somewhere you can go. Suncheon Bay
# stays as the Korean tidal flat; San Javier already covers the missions.
REMOVE = {209: 'Kujataa Greenland', 281: 'Precolumbian Chiefdom Settlements with Stone Spheres of the Diquís',
          283: 'Painted Churches in the Troodos Region', 379: 'Getbol, Korean Tidal Flats',
          400: 'Jesuit Missions of Chiquitos', 524: 'Hyrcanian Forests (Iran)',
          531: 'Gondwana Rainforests of Australia', 553: 'Colchic Rainforests and Wetlands',
          56: 'South Georgia Island'}

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    original = HERE / 'original_names.json'  # row numbers refer to this frozen list
    data = json.loads((ROOT / 'assets/all_landmarks.json').read_text(encoding='utf8'))
    if not original.exists():
        names = set(json.loads((ROOT / 'assets/new_landmarks_2026_12.json').read_text(encoding='utf8')))
        original.write_text(json.dumps([x['name'] for x in data if x['name'] in names], ensure_ascii=False), encoding='utf8')
    rows = json.loads(original.read_text(encoding='utf8'))
    assert all(rows[n] == name for n, name in REMOVE.items())
    attrs = {}
    for group, numbers in ATTRS.items():
        for n in map(int, numbers.split()):
            assert n not in attrs, (n, rows[n])
            attrs[n] = group.split(',')
    missing = [(n, rows[n]) for n in range(len(rows)) if n not in attrs]
    assert not missing, missing
    known = {a for x in data if x['name'] not in set(rows) for a in x['attributes']}
    assert all(a in known for v in attrs.values() for a in v)
    taken = {x['name'].lower() for x in data if x['name'] not in set(rows)}
    final = [RENAME.get(n, rows[n]) for n in range(len(rows))]
    assert len(set(f.lower() for f in final)) == len(final)
    print('name already used:', [f for f in final if f.lower() in taken])
    old = {x['name']: x for x in data}
    print('categories changed:', sum(old[rows[n]]['attributes'] != attrs[n] for n in attrs), '| renamed:', len(RENAME), '| removed:', len(REMOVE))
    (HERE / 'review.json').write_text(json.dumps(
        [{'old': rows[n], 'name': final[n], 'attributes': attrs[n]} for n in range(len(rows)) if n not in REMOVE],
        ensure_ascii=False, indent=1), encoding='utf8')

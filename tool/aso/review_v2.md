# Play 스토어 등록정보 원어민 검수 (v2 → v3)

- 대상: 22개 로케일(en-US 제외, es-US는 es-419 복사본). 결과 파일: `tool/aso/listings_v3.json`
- 검증: JSON 유효, 짧은 설명 전부 80자 이하이며 "Travelog" 없음, 전체 설명 전부 4000자 이하, 이모지 없음, 짧은 설명이 본문에 그대로 반복되지 않음, 제목은 v2와 같음, es-US == es-419 (스크립트로 확인)
- 원칙: 틀렸거나 분명히 약한 곳만 고쳤고 구조는 유지함. 확신이 없는 곳은 고치지 않고 "확신 낮음"에 적음

## 가장 심각한 문제 (먼저 볼 것)

1. **el-GR: 1인칭 키워드를 억지로 끼워 넣음.** 존댓말 2인칭 문장 안에 `χώρες που έχω επισκεφτεί`(내가 방문한 나라)를 그대로 넣어서 "'내가 방문한 나라'를 표시하세요"가 됨. 첫 단락, 국가 탭 설명, 마지막 문장까지 4곳이었고 원어민이 보면 바로 기계 생성으로 느낄 수준
2. **es-419 / es-US: 중남미 현지화가 전혀 안 됨.** v2 텍스트가 es-ES와 글자 하나까지 같았음(Añade, has visitado, enseñarlo, rascar). 중남미 표현으로 바꿈
3. **id: 기능 2개 누락.** "캘린더로 지난 여행 보기"와 "지리·기후·인구·경제별 통계 보기" 불릿이 빠져 있었음. 복원함
4. **ro: 의미 오류.** `locuită`는 '살았던 나라'가 아니라 '사람이 사는(유인의) 나라'라는 뜻
5. **bg: 없는 기능을 지어냄.** "지역별 방문국 보기"(`вижте посетени страни по региони`)는 키워드를 넣으려고 덧붙인 문장. 짧은 설명은 반말인데 본문은 존댓말이라 높임도 섞여 있었음
6. **수작업 5개(ko/fr/pt/es/it)와 pt-BR/es-419: 사실 누락과 AI 과장.** 국가 상태 3종(방문/거주/위시리스트), 최장·최단 비행, UNESCO 1,200+ 수치가 모두 빠져 있었음. "AI가 여행 일기를 써 준다"는 표현은 원문("AI가 사진을 정리한다")보다 과장된 기능 약속이라 정책상 위험. 모두 영어 원문에 맞춤
7. **철자·문법 오류:** cs `Řikejte`(→Říkejte)와 `Časté cestující`(격 오류), pl `Częsti podróżni`(없는 어형), ru `Добавляйте ... и видите`(명령형 자리에 직설법), sr `Често путнике`, ms `tempat yang pernah anda pergi`(전치사 ke 누락), vi `đố cờ`('장기 퀴즈'로 읽힘)
8. **거의 모든 생성 로케일에 공통된 번역투:** 마지막 문단의 "Call it my travel map…: it all lives in Travelog"를 직역해 1인칭과 2인칭이 섞임. 'country counters'와 'frequent flyers'도 직역됨. 모두 현지 표현으로 바꿈

## 요약표

| 로케일 | 판정 | 수정 수 | 짧은 설명 변경 |
|---|---|---|---|
| de-DE | 경미한 수정 | 10 | 아니오 |
| ru-RU | 수정 필요 | 12 | 아니오 |
| id | 수정 필요 | 10 | 아니오 |
| th | 수정 필요 | 5 | 아니오 |
| vi | 수정 필요 | 8 | 아니오 |
| pl-PL | 수정 필요 | 7 | 아니오 |
| nl-NL | 경미한 수정 | 9 | 예 |
| ms | 수정 필요 | 9 | 아니오 |
| ar | 수정 필요 | 8 | 아니오 |
| el-GR | 수정 필요 | 8 | 아니오 |
| ro | 수정 필요 | 12 | 아니오 |
| sr | 수정 필요 | 10 | 예 |
| hu-HU | 수정 필요 | 12 | 아니오 |
| cs-CZ | 수정 필요 | 9 | 아니오 |
| bg | 수정 필요 | 10 | 예 |
| pt-BR | 수정 필요 | 7 | 아니오 |
| es-419 | 수정 필요 | 11 | 예 |
| ko-KR | 경미한 수정 | 6 | 예 |
| fr-FR | 경미한 수정 | 6 | 아니오 |
| pt-PT | 경미한 수정 | 5 | 아니오 |
| es-ES | 경미한 수정 | 5 | 아니오 |
| it-IT | 경미한 수정 | 5 | 아니오 |
| es-US | es-419와 동일 | (es-419 복사) | 예 |

## 로케일별 변경 (before → after — 이유)

### de-DE
- `Reise Tracker` → `Reise-Tracker` — 독일어 합성어는 붙이거나 하이픈 필수(띄어쓰기는 철자 오류). `Tracker`는 제목에도 있고 독일어에서 Fitness-Tracker처럼 일상어라 유지
- `deiner Bucket List` → `deiner Reise-Wunschliste` (2곳) — 영어 잔존(독일에서도 쓰이지만 소유자 규칙상 교체)
- `Sieh deine Anzahl besuchter Länder und den Anteil ... den du bereist hast` → `Sieh die Zahl deiner besuchten Länder und welchen Anteil der Welt ... du schon bereist hast` — 관계절이 '대륙'에 걸려 의미가 꼬임
- `Airlines` → `Fluggesellschaften` — 영어 단어
- `Verfolge die über 1.200 UNESCO-Welterbestätten, die du besucht hast` → `Halte auf einer Karte fest, welche der über 1.200 ... du besucht hast` — '추적하다' 직역
- `Für wen Travelog ist` → `Für wen ist Travelog?` — 종속절 어순이라 제목으로 어색
- `Länderzähler, die auf jedes Land der Welt hinarbeiten` → `Ländersammler, die jedes Land der Welt bereisen wollen` — 'country counters' 직역(없는 말)
- `alles lebt in Travelog` → `In Travelog hast du alles an einem Ort` — 'lives in' 직역; 마지막 문장 sieh/gesehen 반복도 정리

### ru-RU
- `Исследуйте штаты, провинции и регионы` → `Отмечайте посещённые штаты, провинции и регионы` — '방문한' 의미 누락
- `Добавляйте посещённые города и видите каждый` → `... и смотрите, как каждый из них появляется` — 명령형 자리에 직설법(видите) 문법 오류
- `самый долгий ... рейс` → `самый длинный ... рейс` — долгий는 '시간이 긴'; 원문은 거리 기준 최장 비행
- `UNESCO`/`AI` → `ЮНЕСКО`/`ИИ` — 헤딩(ЮНЕСКО)과 본문 불일치, 러시아어 통용형으로 통일
- `Журнал полетов` → `Журнал полётов` — 본문의 ё 표기와 통일
- `для своего путешествия мечты` → `где мечтаете побывать` — '꿈의 여행용 위시리스트'로 뜻이 어긋남
- `Те, кто считает страны` → `Коллекционеры стран` — 'country counters' 직역
- `близких мест` → `мест поблизости` — 어색한 연어
- `Называйте это моей картой ...: всё хранится в Travelog` → `Карта путешествий, скретч-карта или дневник поездок — всё это есть в Travelog` — 영어 직역 + 1인칭 소유격 혼용
- `Travelog - это` → `Travelog — это` — 러시아어 정서법상 대시

### id
- (누락 복원) AI 여행 일지 섹션에 `- Lihat kembali perjalanan sebelumnya di kalender`(캘린더로 지난 여행 보기), 통계 섹션에 `- Lihat perjalanan Anda berdasarkan geografi, iklim, populasi, ekonomi, dan lainnya`(지리·기후·인구·경제별 보기) 추가 — 영어 원문 기능 2개가 빠져 있었음
- `rencana itinerary` → `rencana perjalanan`, `setiap trip` → `setiap perjalanan` — 영어 잔존
- `Tandai negara dikunjungi, kota, penerbangan, dan landmark` → `Tandai negara, kota, penerbangan, dan landmark yang pernah Anda kunjungi` — 'yang' 없는 전보체라 문장으로 어색
- `Aplikasi ini berfungsi sebagai ... dalam satu aplikasi` → `Travelog sekaligus menjadi ...` — '앱'이 한 문장에 두 번
- `Pencatat negara dikunjungi yang ingin mencapai` → `Kolektor negara yang ingin menjelajahi` — 직역
- `Penumpang sering` → `Orang yang sering terbang` — 'frequent flyer' 직역(어순 부자연)
- `Sebut saja peta perjalanan saya atau peta kikis saya, semuanya tersimpan di Travelog` → `Peta perjalanan, peta kikis, atau jurnal perjalanan, semuanya ada di Travelog` — 영어 직역

### th
- 첫 문장 `แผนที่ประเทศที่เคยไปที่ช่วยให้คุณ...` (주어 없는 키워드성 조각문) 삭제, `บนแผนที่เที่ยวของฉัน`(내 여행 지도) → `บนแผนที่เที่ยวของคุณ`(당신의) — 2인칭 문장에 1인칭이 섞인 키워드 끼워넣기
- `บันทึกเมืองและประเทศลงในรายการที่อยากไปเพื่อวางแผนรายการสถานที่ที่อยากไป...ของการเดินทาง` → `บันทึกเมืองและประเทศที่อยากไปให้ได้สักครั้งในชีวิตไว้ในรายการที่อยากไป` — 같은 말 반복, 꼬인 문장
- 헤딩 `สำหรับใคร`(누구를 위해) → `Travelog เหมาะกับใคร`(누구에게 맞나) — 주어 없는 헤딩
- `ผู้โดยสารเครื่องบินบ่อย` → `คนที่บินบ่อย` — 'frequent flyer' 직역
- `ดูว่าคุณเคยไปถึงโลกมากแค่ไหน` → `ดูว่าคุณได้เห็นโลกไปแล้วมากแค่ไหน` — '세계에 얼마나 도달했나' 어색

### vi
- `có một theo dõi du lịch duy nhất` → `có một công cụ theo dõi du lịch duy nhất` — 동사구(theo dõi)를 명사처럼 써 비문; 첫 단락도 같은 문제 + `trong một nơi duy nhất` → `trong cùng một ứng dụng`
- `đố cờ` → `đố quốc kỳ` — cờ는 '장기/체스'로도 읽힘(국기 퀴즈가 아님)
- `địa điểm gần đây` → `địa điểm ở gần bạn` — gần đây는 '최근'으로 먼저 읽힘
- `Dành cho ai` → `Travelog dành cho ai` — 주어 없는 헤딩
- `Người đếm quốc gia đang hướng tới...` → `Người sưu tầm quốc gia, muốn đặt chân tới...` — 'country counters' 직역
- `Lưu nhật ký chuyến đi ... như một nhật ký du lịch` → `Lưu ghi chép chuyến đi ... thành một cuốn nhật ký du lịch` — nhật ký 중복
- 마지막 문단 `bản đồ du lịch của tôi` → `bạn gọi đó là bản đồ du lịch` — 1인칭/2인칭 혼용

### pl-PL
- `Częsti podróżni` → `Osoby, które często latają` — 철자/어형 오류(Częsti는 없는 형태)
- `udział, jaki stanowisz w całym świecie` → `jaką część świata i każdego kontynentu już poznałeś` — '네가 세계에서 차지하는 비율'로 뜻이 틀림
- `Poznaj odwiedzone stany...` → `Zaznaczaj także odwiedzone stany...` — '방문한 주를 알아가라'는 어색한 직역
- `Travelog to tracker podróży i mapa podróży` → `Travelog to mapa podróży` — 첫 단락에 tracker podróży 2회 중복(스터핑); 두 번째 문장과 '대상' 섹션의 tracker는 순위 4위 검색어라 유지
- 헤딩 `Zabytki i UNESCO` → `Zabytki i światowe dziedzictwo UNESCO` — 'UNESCO'만 있으면 의미 불완전
- `zobacz każde` → `oglądaj każde` — 미완료상 명령형과 상(aspect) 맞춤
- `Nazywaj ją moją mapą podróży...` → `Mapa podróży, mapa zdrapka czy dziennik podróży: wszystko to znajdziesz w Travelog` — 영어 직역

### nl-NL
- 짧은 설명 `Bezochte landen bijhouden op je reiskaart en ontdek ...` → `Houd bezochte landen bij op je reiskaart en ontdek ...` — 부정사(bijhouden)와 명령형(ontdek) 혼용
- `reisbucketlist` → 삭제, `Zet steden en landen die je nog wilt zien op je wensenlijst` — 영어 합성어 + 위시리스트와 중복
- `reislogs` → `reisverslagen` — 영어 잔존
- `Ga dieper met bezochte staten` → `Houd ook bezochte staten ... bij` — 'go deeper' 직역
- `zie de wereld zich met elke reis vullen` → `zie hoe de wereld zich met elke reis vult` — 어순 어색
- `Zie al je routes getekend op` → `Bekijk al je routes op` — 직역
- `Volg de 1.200+ UNESCO-...` → `Houd op een kaart bij welke van de 1.200+ ...` — 'track' 직역(volgen=팔로우)
- `die werken aan elk land ter wereld` → `die alle landen ter wereld willen bezoeken` — 직역
- `Noem het mijn reiskaart...: alles staat in Travelog` → `Reiskaart, kraskaart of reislogboek: in Travelog staat alles bij elkaar` — 직역, 1인칭 혼용

### ms
- `tempat yang pernah anda pergi`(2곳) → `tempat yang pernah anda lawati`, `"di mana saya pernah pergi?"` → `"ke mana saya pernah pergi?"` — pergi는 전치사 ke가 필요(문법 오류)
- `setiap trip`, `trip lama` → `setiap perjalanan`, `perjalanan lalu` — 영어 잔존
- `Log bandar ... dipin` → `Catat bandar ... ditanda` — 영어 동사 차용(log, pin)
- `iklim, populasi dan ekonomi` → `..., ekonomi dan banyak lagi` — 원문 'and more' 누락
- `Penumpang kerap` → `Mereka yang kerap terbang` — 'frequent flyer' 직역
- `Panggil ia peta perjalanan saya...` → `Sama ada peta perjalanan, peta gosok atau log perjalanan, semuanya ada dalam Travelog` — 영어 직역(Call it...)

### ar
- `أو عشت فيها، أو أضفها إلى قائمة الأمنيات` → `أو دولة عشت فيها، أو دولة في قائمة أمنياتك` — 나열 중간에 명령형(أضفها '추가해라')이 끼어 문장 구조 깨짐
- `خريطة خدش` → `خريطة كشط` (3곳) — '긁힌 상처 지도'에 가까운 직역; 아랍어 스크래치 제품/경쟁앱은 كشط 사용
- `قائمة أمنيات تشكل جزءًا من قائمة أهدافك في السفر` → `المدن والدول التي تحلم بزيارتها في قائمة أمنياتك` — 'bucket list' 억지 직역
- `نوع المسافر الذي أنت عليه` → `أي نوع من المسافرين أنت` — 직역투
- `لمن هو Travelog` → `لمن صُمّم Travelog` — 헤딩으로 어색
- `المسافرون الدائمون` → `من يسافرون جوًا باستمرار` — '상시 여행자'로 frequent flyer 의미가 아님
- `سمّها خريطة سفري ... سجل رحلاتي` → `سواء سمّيتها خريطة السفر ...` — 1인칭 혼용 직역

### el-GR
- **(심각)** 키워드 `χώρες που έχω επισκεφτεί`(내가 방문한 나라)를 2인칭 존칭 문장 안에 억지로 끼워 넣음: `Σημειώστε τις χώρες που έχω επισκεφτεί`(당신은 '내가 방문한 나라'를 표시하세요), `ως χώρα που έχω επισκεφτεί, ως χώρα όπου έχω ζήσει`, `τα μέρη που έχω πάει`, 마지막 `Ξεκινήστε με τις χώρες που έχω επισκεφτεί` → 모두 `έχετε`(당신이)로 교정. 짧은 설명과 헤딩의 1인칭은 라벨형이라 유지
- 첫 단락에 제목 키워드 `χάρτης ταξιδιών`이 없고 `εργαλείο παρακολούθησης ταξιδιών`이 2회 반복 → 첫 문장을 `Το Travelog είναι ο χάρτης ταξιδιών σας...`로
- `χάρτη ξυσίματος` → `ξυστός χάρτης` (3곳) — 직역; 그리스 시장 제품명/경쟁앱은 'Ξυστός Χάρτης'
- `να την σημειώσετε` → `να τη σημειώσετε` — 어말 -ν 탈락 규칙
- `Εμβαθύνετε με επισκεφθείσες πολιτείες` → `Πηγαίνετε πιο βαθιά και σημειώστε πολιτείες ... που έχετε επισκεφτεί` — 고어 분사, 어색
- `Χώρες, ηπείρους, ...` → `Χώρες, ήπειροι, ...` — 격 불일치(목적격 섞임)
- `Συχνοί ταξιδιώτες` → `Όσοι πετούν συχνά` — frequent flyer 의미 약화
- `Ονομάστε το χάρτη σας ... όλα ζουν στο Travelog` → `Χάρτης ταξιδιών, ξυστός χάρτης ή ταξιδιωτικό ημερολόγιο: όλα βρίσκονται στο Travelog` — 'lives in' 직역

### ro
- **(의미 오류)** `drept vizitată, locuită sau pe lista de dorințe` → `drept vizitată, ca țară în care ai locuit sau ca destinație pe lista de dorințe` — locuită는 '사람이 사는(유인의)' 나라라는 뜻이 됨
- `hartă de tip scratch`, `hartă scratch`, `harta mea scratch` → `hartă răzuibilă` — 영어 잔존; 루마니아 시판 스크래치 맵 명칭은 'hartă răzuibilă'
- `tracker de călătorii`(2곳) → `evidență a călătoriilor` / `o singură aplicație` — 영어 잔존, 검색어 `tracker calatorii`는 반려동물 GPS 앱이 점령
- `ponderea ... pe care le-ai parcurs` → `ce procent din lume și din fiecare continent ai acoperit` — 성·수 불일치 비문
- `Explorează mai în detaliu statele...` → `... marchează statele, provinciile și regiunile vizitate` — '방문한' 의미 누락
- `situri UNESCO` → `situri din patrimoniul mondial UNESCO` — 세계유산 누락
- `lasă AI să` → `lasă AI-ul să` — 루마니아어 관사 굴절
- `un test zilnic, un quiz ..., un quiz` → 전부 `test` — 한 문장 안 용어 혼용
- `Trimite harta` → `Distribuie harta` — 공유(share)의 표준 UI 용어
- 헤딩 `Pentru cine este Travelog` → `Cui i se potrivește Travelog` — 아래 목록이 여격(Călătorilor...)이라 헤딩과 문법 불일치
- `Spune-i harta mea ...: totul trăiește în Travelog` → `Hartă de călătorie, hartă răzuibilă sau jurnal de drum: totul se află în Travelog` — 직역

### sr
- 짧은 설명 `означите сваку земљу и пратите свој свет`(당신의 세계를 팔로우하세요) → `Посећене државе на вашој мапи путовања: означите земље, градове и летове` — 'пратите свој свет'가 어색한 직역
- `с сваким` → `са сваким` — с/з 앞에서는 са가 규범
- `Често путнике` → `Оне који често лете` — 문법 오류(부사+명사, '자주 여행자들')
- `Бројаче држава који теже ка свим државама` → `Колекционаре држава који желе да посете све државе света` — 'country counters' 직역
- `нека AI их организује` → `нека их AI организује` — 접어(их) 위치 오류
- `Истражите посећене државе, покрајине...` → `... означите посећене савезне државе, покрајине...` — '국가 안의 국가'로 읽히는 모호성 해소
- `листу животних путовања` → `градове и државе које желите да посетите` — 부자연스러운 조어
- `лет који сте направили` → `лет којим сте летели` — 'made a flight' 직역
- `Апликација ... функционише као праћење путовања` → `Travelog је истовремено апликација за праћење путовања...` — '추적(행위)으로 기능한다'는 비문
- `Назовите је мојом мапом...` → `Мапа путовања, скреч мапа или путни дневник: све је на једном месту у апликацији Travelog` — 직역, 대명사 је가 가리키는 대상 없음

### hu-HU
- `Travelog egy utazási térkép` → `A Travelog egy ...` — 고유명사 앞 관사 누락(본문 다른 곳은 a Travelog)
- 헤딩 `Meglátogatott országok térkép` → `Meglátogatott országok térképe` — 소유 접미사 누락 비문(검색어 형태를 그대로 넣은 것)
- `Pipáld ki a 9500+ látnivalót ... kezdve ... át` → `Pipálj ki több mint 9500 látnivalót a világcsodáktól ... a hidakig` — '~부터 ~까지' 구문 미완결
- `mindegyiket jelöld meg` → `lásd mindegyiket` — 원문은 '핀으로 표시된 것을 보라'
- `Adj hozzá fotóidat` → `Add hozzá a fotóidat` — 정/부정 활용 불일치
- `Nézd vissza ... naptáron` → `Tekintsd át ... egy naptárban` — 어색
- `Országszámlálóknak` → `Országgyűjtőknek` — 'country counters' 직역
- `Gyakori utasoknak` → `Azoknak, akik sokat repülnek` — 직역
- `hol is jártam? és` → `„hol is jártam?”, és` — 인용부호 누락
- 개인정보 `emlékeidhez`(추억) → `jegyzeteidhez`(메모) + `általad kiválasztott`(직접 고른) — 원문 의미 복원
- `Hívd saját utazási térképemnek...: mindez a Travelogban él` → `Utazási térkép, kaparós térkép vagy utazási napló: a Travelogban minden egy helyen van` — 2인칭 명령+1인칭 소유 혼용 직역

### cs-CZ
- `Řikejte` → 문장 교체 — 철자 오류(Říkejte) + `moje cestovní mapa...` 1인칭 직역 → `Cestovní mapa, stírací mapa nebo cestovní deník: vše najdete v Travelogu`
- `Časté cestující` → `Těm, kdo často létají` — 격 오류 + frequent flyer 오역; 헤딩 `Komu je Travelog určen`(여격 질문)에 맞게 목록 4개를 모두 여격으로(Cestovatelům, Sběratelům zemí, Těm, Každému)
- `cestovní tracker`(2곳) → `přehled cest` / `jednu aplikaci` — 영어 잔존(검색어도 타 트래커 앱 위주)
- 첫 문장 `cestovní mapa a přehled navštívených zemí pro každé místo` → `cestovní mapa pro všechna místa`, 다음 문장 `na své mapě země` → `na své cestovní mapě navštívené země` — 뒤엉킨 문장 정리 + 핵심어를 자연스럽게 배치
- `a vidíte každé z nich` / `Vidíte všechny své trasy` → `prohlédněte si` — 명령형 목록 속 직설법(문법 불일치)
- `Pronikněte hlouběji díky navštíveným státům` → `Jděte do detailu a označte navštívené státy` — 직역
- `které jste prošli` → `které jste procestovali` — prošli는 '걸어서 지나간'
- `vyzvěte` → `vyzývejte` — 같은 줄 미완료상 동사와 상 일치
- `"kde jsem všude byl?"` → `„kde jsem všude byl?“` — 체코어 인용부호

### bg
- 짧은 설명 `Отбелязвай ...`(반말 명령) → `Отбелязвайте посетените държави и градове на вашата карта на пътуванията` — 본문은 존댓말(вие)이라 높임 불일치
- `и вижте посетени страни по региони`(지역별 방문국 보기) 삭제 — 원문에 없는 기능을 키워드(посетени страни) 삽입용으로 덧붙임
- `ЮНЕСКО световно наследство`(2곳) → `световно наследство на ЮНЕСКО` — 영어식 어순
- `приложение за карта на пътувания за всяко място` → `вашата карта на пътуванията за всяко място` — 어색한 연쇄
- `Работи като проследяване на пътувания, като скреч карта и като...` → `Едновременно е приложение за проследяване на пътувания, дигитална скреч карта и...` — 비문('추적으로 작동'), 'digital' 누락
- `и вижте` → `и разглеждайте` — 미완료상 명령형 목록과 상 일치
- `проследяваща карта` → `едно приложение` — 어색한 조어
- `Броячи на държави` → `Колекционери на държави` — 'country counters' 직역
- `Наричайте я моята карта ... моят дневник: всичко живее в Travelog` → `Карта на пътуванията, скреч карта или дневник на пътуванията: всичко е в Travelog` — 직역 + моят(주격) 격 오류

### pt-BR
- **(현지화)** 포르투갈식 표현 정리: `num relance` → `de relance`; 소유격 앞 관사 생략(브라질식) `o seu mapa`/`as suas fotos`/`os seus voos` → `seu mapa`/`suas fotos`/`seus voos` (전치사 결합형 `no seu`, `às suas`는 유지). SEO 보고서도 pt-BR은 `o seu → seu`로 바꾸라고 했으나 본문에는 미반영 상태였음. 나머지(registro, Patrimônio, câmera, nômades, em um, Por que)는 이미 브라질식으로 맞음
- `Seja você alguém que visitou 5 países ou 150` → `Não importa se você já visitou 5 países ou 150:` — 어색한 구문
- (누락 복원) pt-PT와 동일: 국가 상태 3종(방문/살았던 곳/위시리스트), 최장·최단 비행, UNESCO `mais de 1.200`
- (과장 교정) `receba um diário de viagem escrito para você` → `deixe a IA organizá-las em um diário de cada viagem`
- `Privacidade e permissões` 뒤 빈 줄 제거

### es-419
- **(현지화 미적용)** v2의 es-419는 es-ES와 글자 하나까지 동일 — 중남미 현지화가 전혀 안 돼 있었음. 교정: `Añade/añadir` → `Agrega/agregar`(5곳), 현재완료 → 단순과거(`has estado` → `estuviste`, `has hecho` → `hiciste`, `has vivido` → `viviste`, `has visitado` → `ya visitaste`, `llevas recorrido` → `ya recorriste`), `enseñarlo` → `mostrarlo`(중남미에서 enseñar는 주로 '가르치다')
- 짧은 설명·본문 `para rascar` → `para raspar` — 중남미에서 rascar는 '가려운 데를 긁다' 느낌, 긁는 복권·지도는 raspar(raspadita)
- es-ES의 누락 복원·과장 교정(국가 상태 3종, 최장·최단 비행, UNESCO 1,200+, AI 일지)도 동일하게 반영
- es-US는 이 es-419와 동일하게 복사

### ko-KR
- 짧은 설명 `비행 기록` → `항공편 기록` — SEO 보고서상 '비행 기록'은 Flightradar24 등 실시간 추적 앱이 점령한 버릴 키워드
- (누락 복원) `방문한 나라를 탭 한 번으로 표시` → `방문한 나라, 살았던 나라, 가고 싶은 나라를...` — 거주/위시리스트 상태 누락
- (누락 복원) 항공 통계에 `가장 길었던 비행과 가장 짧았던 비행`, 유네스코에 `1,200곳이 넘는` 추가
- (과장 교정) `AI가 여행 일기를 써 드립니다` → `AI가 여행별 일기로 정리해 드립니다` — 원문은 사진 정리
- `벽에 거는 스크래치 맵처럼, 하지만 언제나 주머니 속에` → `벽에 거는 스크래치 맵을 언제나 주머니 속에` — 영어 'like..., but always in your pocket' 번역투

### fr-FR
- (누락 복원) `Marquez les pays visités d'un simple geste` → `... comme visité, comme pays où vous avez vécu ou dans votre liste d'envies...` — '살았던 곳/위시리스트' 누락
- (누락 복원) 항공 통계에 `vos vols le plus long et le plus court` 추가, UNESCO `Suivez les sites...` → `Voyez lesquels des plus de 1 200 sites ... vous avez visités`
- (과장 교정) `obtenez un journal de voyage rédigé pour vous` → `laissez l'IA les organiser en un journal pour chaque voyage`
- `utilisées` → `utilisés` — 여성+남성 명사(photos, appareil photo) 병렬이면 남성 복수 일치
- `se colorier au fil du temps` → `se remplir de couleurs au fil de vos voyages` — colorier의 재귀형은 부자연

### pt-PT
- (누락 복원) 국가 상태 3종: `Marque os países visitados com um toque` → `Com um toque, marque cada país como visitado, onde viveu ou na sua lista de desejos...` — '살았던 곳/위시리스트' 누락
- (누락 복원) 항공 통계에 `o voo mais longo e o mais curto`(최장·최단 비행) 추가
- (누락 복원) UNESCO `Acompanhe os sítios ... que já visitou` → `Veja quais dos mais de 1200 sítios ... já visitou` — 1,200+ 수치 누락
- (과장 교정) `receba um diário de viagem escrito para si`(당신을 위해 쓰인 일지를 받으세요) → `deixe a IA organizá-las num diário de cada viagem` — 원문은 AI가 사진을 '정리'; '써 준다'는 과장
- `Privacidade e permissões` 헤딩 뒤 빈 줄 제거 — 형식 통일

### es-ES
- (누락 복원) `Marca los países visitados con un toque` → `... como visitado, como lugar donde has vivido o en tu lista de deseos...` — '살았던 곳/위시리스트' 누락
- (누락 복원) 항공 통계에 `el vuelo más largo y el más corto` 추가
- (누락 복원) `Lleva la cuenta de los sitios Patrimonio...` → `Descubre cuáles de los más de 1200 sitios Patrimonio de la Humanidad has visitado` — 1,200+ 수치 누락
- (과장 교정) `recibe un diario de viaje escrito para ti` → `deja que la IA las organice en un diario de cada viaje` — AI가 일지를 '써 준다'는 과장
- 헤딩 `Juegos y quizzes de geografía` → `Juegos de geografía` — quizzes는 비표준 복수형(RAE는 quiz 불변). 본문의 `Quiz diario`는 스페인 앱에서 흔한 표기라 유지

### it-IT
- `backpacker, frequent flyer` → `chi viaggia zaino in spalla, chi vola spesso` — 영어 잔존
- (누락 복원) 국가 상태 3종(`come luogo in cui hai vissuto o nella tua lista dei desideri`), `il volo più lungo e quello più corto`, UNESCO `oltre 1.200` 추가
- (과장 교정) `ricevi un diario di viaggio scritto per te` → `lascia che l'IA le organizzi in un diario per ogni viaggio`

## 확신 낮음 (고치지 않았거나 판단 근거가 약한 것)

- **de-DE**: `Flugbuch`는 원래 조종사 비행일지 뜻. 승객용으로도 이해는 되므로 유지
- **ru-RU**: `скретч-карта`는 러시아에서 실물 상품명으로 통용되지만 검색어 `скретч карта`는 복권/스크래치 카드 앱이 상위. 본문 3회 사용 유지, 짧은 설명에는 없음(적절)
- **id**: `peta kikis`(스크래치 맵)가 인니에서 실제로 쓰이는 말인지 확신 낮음(현지는 영어 'scratch map'을 그대로 쓰는 경향). `landmark`는 인니어 일상어로 보고 유지. 핵심어 `peta perjalanan`은 검색 결과가 Google Maps 등 내비 앱 위주라 순위 기대 낮음
- **th**: 태국어는 판단력이 가장 약한 언어. `ตัวติดตามการเดินทาง`(트래커 직역)은 검색 결과가 GPS 추적 앱 위주이고 일상어인지 불확실하나 유지. `ควิซ`(퀴즈 음차)·`ทริป`(트립)은 태국어 일상 차용어로 판단해 유지. 대부분 핵심어 순위 0이라 키워드 효과 판단 근거가 약함
- **vi**: 핵심어 `bản đồ du lịch`는 Google Maps/내비 앱이 상위라 순위 기대 낮음. `quốc gia đã đi`(23위)가 실질 주력어로 짧은 설명·첫 단락에 이미 있음
- **pl-PL**: `tracker podróży`는 영어 차용어지만 폴란드 검색 4위 키워드이고 실사용 표현이라 유지. 남성형(byłeś, poznałeś)만 사용 — 폴란드 앱 문구의 관행이라 유지
- **nl-NL**: `badges`, `quiz`는 네덜란드어 일상어로 보고 유지. 네덜란드 검색 데이터는 우리 순위가 전부 0이고 `reiskaart` 검색 결과가 교통카드류 앱이라, 제목 키워드 `reiskaart`보다 `bezochte landen`·`reistracker`가 실효 키워드
- **ms**: 말레이어는 판단력이 약한 언어. `peta gosok`(스크래치 맵 직역)은 검색 데이터상 실사용 흔적이 없음(경쟁 앱은 'Peta Scratch Dunia'); 소유자 규칙상 그대로 둠. 핵심어 `negara yang dilawati`는 이미 2위로 잘 작동 중이라 구조 변경 안 함
- **ar**: `خريطة السفر`는 검색 결과 8개뿐(검색량 낮음)이고 `متتبع السفر`(8위)·`الدول التي زرتها`(23위)가 실효 키워드 — 짧은 설명은 이미 후자를 포함
- **el-GR**: 그리스어 `ημερολόγιο`는 '일기'와 '달력'이 같은 단어라 `Ανατρέξτε σε παλιά ταξίδια μέσα από ένα ημερολόγιο`(달력)가 일지로 읽힐 수 있으나 대안이 마땅치 않아 유지. `tracker ταξιδιών`(5위)는 영어라 본문에 넣지 않음
- **ro**: `harta călătoriilor` 검색 결과는 무관 앱 위주라 실검색량 의문. 실효 키워드는 `țări vizitate`/`tari vizitate`(12·16위)
- **sr**: 세르비아어는 판단력이 약한 언어. `скреч мапа`(음차)는 현지 상품명으로 통용된다고 보고 유지. 키릴 문자만 사용했는데 세르비아 Play 사용자 상당수가 라틴 문자로 검색(evidence에도 라틴 앱명 다수) — 키릴 본문이 라틴 검색어에 매칭되는지는 확인 불가
- **hu-HU**: `AI`는 헝가리어에서 MI(mesterséges intelligencia)가 표준 약어지만 AI도 널리 쓰여 유지. `utazási térkép` 검색은 내비 앱 위주
- **cs-CZ**: `cestovní mapa` 검색은 내비 앱(Mapy.com) 위주 — 실효 키워드는 `navštívené země`(17위)
- **bg**: 제목 키워드 `карта на пътувания` 검색은 대중교통 앱이 점령(검색량도 낮음). 실효 키워드는 `посетени държави`(8위)·`карта посетени държави`(13위)
- **es-419**: `mapa para raspar`는 중남미 검색 데이터가 없어 근거는 언어 감각뿐. 멕시코 외 지역(아르헨티나 등)은 차이가 있을 수 있음.
- **fr-FR**: `Carnet de vol`은 원래 조종사 비행일지 용어지만 승객용 앱에서도 통용되어 유지. `badges`, `quiz`는 프랑스어 일상어. `carte du monde à gratter`는 SEO 보고서 지침대로 1회만 사용 — 적절
- **pt-PT**: `quizzes`, `Rankings`는 포르투갈어 일상 차용어로 보고 유지. 수작업 초안이라 구조가 영어 원문과 다르며(공유·왜 Travelog 섹션 등) 구조는 손대지 않음
- **it-IT**: `tracker di viaggi`는 영어지만 SEO 보고서상 `tracker viaggi` 7위로 이미 성과가 있는 검색어라 짧은 설명·첫 단락에 유지(이탈리아에서 'tracker'는 일상 차용어). `badge`, `quiz`, `app`도 일상어로 유지
- **공통**: 판단력이 상대적으로 약한 언어는 태국어, 말레이어, 세르비아어, 인도네시아어, 아랍어. 이 언어들은 명백한 오류와 직역투만 고쳤고, 어휘 선택은 원어민 확인을 권장

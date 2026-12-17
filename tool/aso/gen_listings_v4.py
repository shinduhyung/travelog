"""listings_v3 + one paragraph per language with search phrases the text was missing (2026-12-14).

  python tool/aso/gen_listings_v4.py   # writes listings_v4.json
"""
import json
from pathlib import Path

HERE = Path(__file__).parent

ADD = {
    'en-US': 'Use it as a country checklist: tick off each place you have been and see what is still left on your list.',
    'ko-KR': '여행 트래커로 다녀온 곳을 차곡차곡 쌓고, 여행 다이어리에는 그날의 기억을 남겨 보세요. 아직 가 보지 못한 곳은 여행 버킷리스트에 담아 두면 됩니다.',
    'it-IT': 'Se cerchi un posto per "i miei viaggi" e "i miei voli", qui ritrovi ogni tappa sulla mappa e ogni tratta nello storico voli.',
    'pl-PL': '„Moja mapa podróży” albo „moja mapa podróżnicza” – jakkolwiek ją nazwiesz, rośnie z każdym wyjazdem. Śledzenie podróży obejmuje kraje, miasta i trasy, a „moje loty” masz zebrane w jednym miejscu.',
    'fr-FR': '« Mes voyages » et « mes vols » se retrouvent au même endroit : chaque pays sur la carte, chaque trajet dans l\'historique des vols.',
    'de-DE': '„Meine Reisekarte“ und „meine Flüge“ findest du an einem Ort: jedes Land auf der Karte, jede Strecke im Flugbuch. Mit Fotos und Notizen wird daraus dein Reisejournal.',
    'hu-HU': 'Az „utazási térképem” minden úttal bővül, a „repülőútjaim” között pedig ott van az összes járat, amelyet felvettél.',
    'nl-NL': 'Noem het "mijn reiskaart" of "mijn wereldkaart": deze wereldkaart met bezochte landen groeit met elke reis. Zo kun je je reizen bijhouden, je vluchten bijhouden onder "mijn vluchten" en herinneringen bewaren in je reisjournaal.',
    'ru-RU': 'Это «моя карта путешествий»: страны, в которых я был, города и маршруты собраны на одной карте, а «мои перелеты» хранят каждый рейс.',
    'es-ES': 'Si buscas un seguimiento de viajes, aquí tienes cada país en el mapa y cada trayecto en tu historial de vuelos.',
    'es-419': 'Si buscas un seguimiento de viajes, aquí tienes cada país en el mapa y cada trayecto en tu historial de vuelos.',
    'es-US': 'Si buscas un seguimiento de viajes, aquí tienes cada país en el mapa y cada trayecto en tu historial de vuelos.',
    'pt-PT': 'É um rastreador de viagens para guardar os lugares visitados: o "meu mapa de viagens" cresce a cada partida.',
    'pt-BR': 'É um rastreador de viagens para guardar os lugares visitados: o "meu mapa de viagens" cresce a cada passeio.',
    'ms': '"Peta scratch dunia" anda diwarnakan sedikit demi sedikit setiap kali anda melawat negara baharu.',
    'th': 'ใช้เป็นแผนที่ท่องเที่ยวส่วนตัว รวมประเทศที่ไปแล้วไว้ในแผนที่ประเทศที่ไปมาแล้ว และดูแผนที่การเดินทางของคุณเติบโตทีละทริป ระบายสีได้เหมือนแผนที่โลกขูด ส่วนรายการเที่ยวบินของฉันเก็บทุกไฟลต์ไว้ครบ',
    'vi': 'Mỗi nước đã đến đều được tô màu trên bản đồ, nên bạn luôn biết mình đã đi được bao xa.',
    'id': 'Jadikan Travelog sebagai jurnal traveling sekaligus peta dunia scratch yang berubah warna setiap kali Anda mengunjungi negara baru.',
    'ar': 'سواء سمّيتها «خريطتي للسفر» أو «خريطة سفري»، فهي خريطة الدول المزارة التي تكبر مع كل رحلة. استخدمها مثل خريطة العالم للكشط، وأضف الأماكن التي سافرت إليها، واحتفظ بكل «رحلاتي الجوية» في قائمة واحدة.',
    'el-GR': 'Οι λίστες «μέρη που επισκέφτηκα», «πόλεις που επισκέφτηκα» και «χώρες που επισκέφτηκα» γεμίζουν με κάθε ταξίδι. Το Travelog είναι ένας χάρτης επισκέψεων, ένα tracker ταξιδιών και ένα scratch map μαζί, με καταγραφή πτήσεων για κάθε διαδρομή.',
    'ro': 'Folosește-o ca tracker de călătorii și ca „harta lumii de zgâriat”, care se colorează cu fiecare țară nouă. La „zborurile mele” găsești fiecare rută.',
    'cs-CZ': '„Moje cestovní mapa“ neboli „moje mapa cest“ roste s každým výletem. Funguje jako cestovní tracker a v přehledu „moje lety“ najdete každou trasu.',
    'sr': '„Моја мапа путовања“ боји се као мапа за гребање са сваком новом земљом. Под „градови које сам посетио“ видите свој списак градова, а под „моји летови“ сваку руту.',
    'bg': '„Моята карта“ се оцветява като стираща карта на света с всяка посетена страна. Използвайте я като тракер за пътувания и пътен дневник, следете „моите полети“ и вижте колко обиколени градове сте събрали.',
}


def main():
    data = json.loads((HERE / 'listings_v3.json').read_text(encoding='utf-8'))
    for loc, para in ADD.items():
        parts = data[loc]['full'].strip().split('\n\n')
        # before the last three blocks: who it is for, privacy, closing line
        data[loc]['full'] = '\n\n'.join(parts[:-3] + [para] + parts[-3:])
        assert len(data[loc]['full']) <= 4000, loc
    (HERE / 'listings_v4.json').write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding='utf-8')
    print(len(ADD), 'locales;', 'untouched:', sorted(set(data) - set(ADD)))


if __name__ == '__main__':
    main()

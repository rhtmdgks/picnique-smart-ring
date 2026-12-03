// Shared by the settings row and the lock-screen notification. Never include
// a ring identifier, the person's name or any health reading.
typedef RingBatteryAlertCopy = ({String title, String hint, String body});

RingBatteryAlertCopy ringBatteryAlertCopy(
  String language,
) => switch (language) {
  'ko' => (
    title: '링 배터리 부족 알림',
    hint: '연결된 링의 배터리가 20% 이하일 때 알려드려요.',
    body: '링 배터리가 {n}% 남았어요. 충전해 주세요.',
  ),
  'es' => (
    title: 'Aviso de batería baja',
    hint: 'Te avisaremos cuando al anillo conectado le quede un 20 % de batería o menos.',
    body: 'A tu anillo le queda un {n} % de batería. Ponlo a cargar.',
  ),
  'pt' => (
    title: 'Aviso de bateria fraca',
    hint: 'Receba um aviso quando a bateria do anel conectado chegar a 20% ou menos.',
    body: 'Seu anel está com {n}% de bateria. Coloque-o para carregar.',
  ),
  'fr' => (
    title: 'Alerte de batterie faible',
    hint: 'Recevez une alerte dès que la batterie de votre bague connectée atteint 20 % ou moins.',
    body: 'Il reste {n} % de batterie à votre bague. Pensez à la recharger.',
  ),
  'it' => (
    title: 'Avviso di batteria scarica',
    hint: 'Ricevi un avviso quando la batteria dell’anello collegato scende al 20% o meno.',
    body: 'La batteria dell’anello è al {n}%. Mettilo in carica.',
  ),
  'fil' || 'tl' => (
    title: 'Abiso kapag mahina na ang baterya',
    hint: 'Makakatanggap ka ng abiso kapag 20% o mas mababa na ang baterya ng nakakonektang singsing.',
    body: '{n}% na lang ang baterya ng singsing. I-charge na ito.',
  ),
  'pl' => (
    title: 'Alert o niskim poziomie baterii',
    hint: 'Powiadomimy Cię, gdy poziom baterii połączonego pierścienia spadnie do 20% lub mniej.',
    body: 'Bateria pierścienia ma jeszcze {n}%. Naładuj pierścień.',
  ),
  'de' => (
    title: 'Warnung bei niedrigem Akkustand',
    hint: 'Du erhältst eine Meldung, wenn der Akku des verbundenen Rings bei 20 % oder darunter liegt.',
    body: 'Dein Ring hat noch {n} % Akku. Lade ihn bitte auf.',
  ),
  'sw' => (
    title: 'Arifa ya betri kuisha',
    hint: 'Pokea arifa betri ya pete iliyounganishwa ikibaki na 20% au chini.',
    body: 'Betri ya pete imebaki na {n}%. Tafadhali ichaji.',
  ),
  'vi' => (
    title: 'Cảnh báo pin yếu',
    hint: 'Nhận thông báo khi nhẫn đang kết nối còn 20% pin trở xuống.',
    body: 'Nhẫn còn {n}% pin. Hãy sạc nhẫn.',
  ),
  _ => (
    title: 'Low ring battery alert',
    hint: 'Get an alert when your connected ring has 20% battery or less.',
    body: 'Your ring has {n}% battery left. Please charge it.',
  ),
};

import 'package:flutter/widgets.dart';
import 'picnique_locale.dart';

class DiagnosticCopy {
  DiagnosticCopy(String code)
    : _parts = (_text[code] ?? _text['en']!).split('|');
  factory DiagnosticCopy.of(BuildContext context) =>
      DiagnosticCopy(PicniqueStrings.of(context).code);
  final List<String> _parts;
  String get title => _parts[0];
  String get toggle => _parts[1];
  String get notice => _parts[2];
  String get unknown => _parts[3];
  String get logs => _parts[4];
  String get empty => _parts[5];
  String get send => _parts[6];
  String get review => _parts[7];
  String get recent => _parts[8];
  String get share => _parts[9];
  String get warning => _parts[10];
  String get erase => _parts[11];
  String get error => _parts[12];
  String get received => _parts[13];
  String get stored => _parts[14];
  String get duplicate => _parts[15];
  String get missing => _parts[16];
  String get time => _parts[17];
  String get cancel => _parts[18];
  bool get complete => _parts.length == 19 && _parts.every((s) => s.isNotEmpty);

  static const _text = {
    'ko':
        '정기 측정 진단|진단 기록|연결 상태, 설정 응답, 측정 시각과 동기화 건수를 이 기기에만 저장해요. 건강 수치와 기기 ID는 제외해요. 최대 30일, 하루 256 KiB.|앱 종료·백그라운드·연결 끊김 중 링 내부 동작은 미관측입니다. 빈 구간만으로 측정 실패를 판단할 수 없어요.|기록 날짜|아직 기록이 없어요.|로그 보내기|첨부 파일 확인|최근 14일|공유 창 열기|측정 시각과 사용 패턴이 포함돼요. 메일에서 받는 사람에 본인 주소를 입력하거나 파일로 저장하세요. 자동 전송되지 않아요.|기록 중지 및 전체 삭제|기록을 처리하지 못했어요. 다시 시도해 주세요.|수신|새 저장|중복|미관측|측정 시각|취소',
    'en':
        'Monitoring diagnostics|Record diagnostics|Connection, schedule replies, sample times and sync counts stay on this device. No health values or device IDs. Up to 30 days, 256 KiB per day.|Ring activity while closed, in the background or disconnected is unobserved. A gap alone cannot prove a missed measurement.|Log date|No logs yet.|Send logs|Review attachments|Last 14 days|Open share sheet|Includes sample times and usage patterns. Enter your own address in Mail or save the files. Nothing is sent automatically.|Stop and delete all logs|Could not process logs. Try again.|Received|New rows|Duplicates|Unobserved|Sample times|Cancel',
    'es':
        'Diagnóstico de mediciones|Registrar diagnóstico|Conexión, ajustes recibidos, horas de medición y recuentos de sincronización solo en este dispositivo. Sin valores de salud ni ID. Hasta 30 días, 256 KiB al día.|Con la app cerrada, en segundo plano o sin conexión no se observa la actividad interna del anillo. Un intervalo vacío no confirma un fallo.|Fecha del registro|Aún no hay registros.|Enviar registros|Revisar adjuntos|Últimos 14 días|Abrir menú para compartir|Se incluyen horarios y patrones de uso. Indica tu dirección de correo o guarda los archivos. No se envían automáticamente.|Detener y borrar todos los registros|No se pudo procesar. Vuelve a intentarlo.|Recibidos|Nuevos|Duplicados|Sin observar|Horas de medición|Cancelar',
    'pt':
        'Diagnóstico das medições|Registrar diagnóstico|Conexão, ajustes recebidos, horários e contagens de sincronização só neste dispositivo. Sem valores de saúde ou IDs. Até 30 dias, 256 KiB por dia.|Com o app fechado, em segundo plano ou desconectado, a atividade do anel não é observada. Um intervalo vazio não confirma falha.|Data do registro|Ainda não há registros.|Enviar registros|Revisar anexos|Últimos 14 dias|Abrir compartilhamento|Inclui horários e padrões de uso. Informe seu próprio e-mail ou salve os arquivos. Não há envio automático.|Parar e apagar todos os registros|Não foi possível processar. Tente novamente.|Recebidos|Novos|Duplicados|Não observado|Horários das medições|Cancelar',
    'fr':
        'Diagnostic des mesures|Enregistrer le diagnostic|Connexion, réglages reçus, heures et décompte des synchronisations sur cet appareil uniquement. Sans valeurs de santé ni identifiant. 30 jours maximum, 256 Kio par jour.|Si l’app est fermée, en arrière-plan ou déconnectée, le fonctionnement de la bague reste inconnu. Une lacune ne prouve pas une panne.|Date du journal|Aucun journal.|Envoyer les journaux|Vérifier les pièces jointes|14 derniers jours|Ouvrir le partage|Inclut les horaires et habitudes d’utilisation. Indiquez votre adresse dans Mail ou enregistrez les fichiers. Aucun envoi automatique.|Arrêter et supprimer tous les journaux|Traitement impossible. Réessayez.|Reçus|Ajoutés|Doublons|Non observé|Heures des mesures|Annuler',
    'it':
        'Diagnostica misurazioni|Registra diagnostica|Connessione, impostazioni ricevute, orari e conteggi di sincronizzazione solo sul dispositivo. Senza valori sanitari o ID. Fino a 30 giorni, 256 KiB al giorno.|Con app chiusa, in background o disconnessa non si osserva l’attività interna dell’anello. Un intervallo vuoto non dimostra un guasto.|Data del registro|Nessun registro.|Invia registri|Controlla allegati|Ultimi 14 giorni|Apri condivisione|Include orari e abitudini di utilizzo. Inserisci il tuo indirizzo e-mail o salva i file. Nessun invio automatico.|Interrompi ed elimina tutti i registri|Operazione non riuscita. Riprova.|Ricevuti|Nuovi|Duplicati|Non osservato|Orari di misurazione|Annulla',
    'fil':
        'Pagsuri sa mga sukat|Itala ang pagsusuri|Sa device lang itinatago ang koneksyon, sagot sa mga setting, oras at bilang ng pag-sync. Walang sukat ng kalusugan o ID. Hanggang 30 araw, 256 KiB bawat araw.|Hindi nakikita ang ginagawa ng singsing kapag sarado o nasa background ang app o walang koneksyon. Hindi patunay ng pagkabigo ang puwang.|Petsa ng tala|Wala pang tala.|Ipadala ang mga tala|Suriin ang mga kalakip|Huling 14 na araw|Buksan ang pagbabahagi|Kasama ang oras at paraan ng paggamit. Ilagay ang sarili mong email o i-save ang mga file. Walang awtomatikong pagpapadala.|Ihinto at burahin ang lahat ng tala|Hindi maproseso. Subukan muli.|Natanggap|Bago|Doble|Hindi naobserbahan|Oras ng mga sukat|Kanselahin',
    'pl':
        'Diagnostyka pomiarów|Zapisuj diagnostykę|Połączenie, odpowiedzi ustawień, godziny i liczby synchronizacji tylko na tym urządzeniu. Bez wyników i identyfikatorów. Do 30 dni, 256 KiB dziennie.|Gdy aplikacja jest zamknięta, działa w tle lub nie ma połączenia, pracy pierścienia nie widać. Luka nie potwierdza awarii.|Data dziennika|Brak dzienników.|Wyślij dzienniki|Sprawdź załączniki|Ostatnie 14 dni|Otwórz udostępnianie|Zawiera godziny i wzorce użycia. Podaj własny adres e-mail lub zapisz pliki. Nic nie zostanie wysłane automatycznie.|Zatrzymaj i usuń wszystkie dzienniki|Nie udało się przetworzyć. Spróbuj ponownie.|Odebrane|Nowe|Duplikaty|Brak obserwacji|Godziny pomiarów|Anuluj',
    'de':
        'Messdiagnose|Diagnose aufzeichnen|Verbindung, Einstellungsantworten, Messzeiten und Anzahl der synchronisierten Einträge nur auf diesem Gerät. Keine Gesundheitswerte oder Geräte-IDs. Bis zu 30 Tage, täglich 256 KiB.|Bei geschlossener App, im Hintergrund oder ohne Verbindung bleibt die Ringaktivität unbeobachtet. Eine Lücke belegt keinen Ausfall.|Protokolldatum|Noch keine Protokolle.|Protokolle senden|Anhänge prüfen|Letzte 14 Tage|Teilen öffnen|Enthält Messzeiten und Nutzungsmuster. Eigene E-Mail-Adresse eingeben oder Dateien sichern. Kein automatischer Versand.|Stoppen und alle Protokolle löschen|Verarbeitung fehlgeschlagen. Erneut versuchen.|Empfangen|Neu|Duplikate|Nicht beobachtet|Messzeiten|Abbrechen',
    'sw':
        'Uchunguzi wa vipimo|Rekodi uchunguzi|Muunganisho, majibu ya mipangilio, nyakati na idadi ya usawazishaji huhifadhiwa hapa tu. Hakuna thamani za afya au vitambulisho. Hadi siku 30, KiB 256 kwa siku.|Programu ikifungwa, ikiwa chinichini au bila muunganisho, shughuli za pete hazionekani. Pengo pekee halithibitishi hitilafu.|Tarehe ya kumbukumbu|Hakuna kumbukumbu bado.|Tuma kumbukumbu|Kagua viambatisho|Siku 14 zilizopita|Fungua menyu ya kushiriki|Inajumuisha saa na mitindo ya matumizi. Weka barua pepe yako au hifadhi faili. Hakuna kinachotumwa kiotomatiki.|Simamisha na ufute kumbukumbu zote|Imeshindikana. Jaribu tena.|Zilizopokelewa|Mpya|Rudufu|Haikuonekana|Nyakati za vipimo|Ghairi',
    'vi':
        'Chẩn đoán phép đo|Ghi nhật ký|Chỉ lưu kết nối, phản hồi cài đặt, giờ đo và số bản ghi đồng bộ trên thiết bị này. Không lưu chỉ số sức khỏe hoặc ID thiết bị. Tối đa 30 ngày, mỗi ngày 256 KiB.|Khi ứng dụng đóng, chạy nền hoặc mất kết nối, không quan sát được hoạt động của nhẫn. Khoảng trống chưa đủ để kết luận lỗi.|Ngày ghi|Chưa có nhật ký.|Gửi nhật ký|Kiểm tra tệp đính kèm|14 ngày qua|Mở bảng chia sẻ|Gồm giờ đo và thói quen sử dụng. Nhập email của bạn hoặc lưu tệp. Không tự động gửi.|Dừng và xóa mọi nhật ký|Không thể xử lý. Vui lòng thử lại.|Đã nhận|Mới lưu|Trùng lặp|Không quan sát được|Giờ đo|Hủy',
  };
}

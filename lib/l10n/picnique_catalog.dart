// Translator columns: Korean source | English | Spanish | Portuguese | Italian | French.
// Portuguese uses Brazilian usage. Use {1}, {2}, etc. for movable arguments.
import 'dart:collection';

import 'packs/catalog_packs.dart';

const picniqueTranslationCodes = [
  'en',
  'es',
  'pt',
  'it',
  'fr',
  ...additionalLanguageCodes,
];

const _messages = r'''
목표 편집|Edit goals|Editar metas|Editar metas|Modifica obiettivi|Modifier les objectifs
일일 활동 목표|Daily activity goals|Metas diarias de actividad|Metas diárias de atividade|Obiettivi giornalieri di attività|Objectifs d’activité quotidiens
저장|Save|Guardar|Salvar|Salva|Enregistrer
정수를 입력해 주세요 ({min}~{max}).|Enter a whole number from {min} to {max}.|Introduce un número entero entre {min} y {max}.|Digite um número inteiro de {min} a {max}.|Inserisci un numero intero da {min} a {max}.|Saisissez un nombre entier de {min} à {max}.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Enter {min}–{max} km, with up to two decimal places.|Introduce de {min} a {max} km, con un máximo de dos decimales.|Digite de {min} a {max} km, com até duas casas decimais.|Inserisci da {min} a {max} km, con al massimo due decimali.|Saisissez une distance de {min} à {max} km, avec deux décimales au maximum.
목표를 저장하지 못했어요.|Couldn’t save your goals.|No se pudieron guardar tus metas.|Não foi possível salvar suas metas.|Impossibile salvare i tuoi obiettivi.|Impossible d’enregistrer vos objectifs.
측정 데이터|Recorded readings|Mediciones registradas|Medições registradas|Misurazioni registrate|Mesures enregistrées
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|For the next {slot} reading, use similar conditions.|En la próxima medición de {slot}, procura repetir las condiciones.|Na próxima medição das {slot}, procure repetir as condições.|Alla prossima misurazione delle {slot}, cerca di ripetere le condizioni.|Lors de la prochaine mesure entre {slot}, reprenez les mêmes conditions.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|For the next {slot} reading, note what you were doing at the time.|En la próxima medición de {slot}, anota qué estabas haciendo.|Na próxima medição das {slot}, anote o que estava fazendo.|Alla prossima misurazione delle {slot}, annota cosa stavi facendo.|Lors de la prochaine mesure entre {slot}, notez ce que vous faisiez.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Your {slot} oxygen readings were higher for 3 consecutive days.|Tu saturación de {slot} fue más alta durante 3 días seguidos.|Sua saturação das {slot} foi mais alta por 3 dias seguidos.|La saturazione tra le {slot} è stata più alta per 3 giorni di fila.|Entre {slot}, votre saturation était plus élevée 3 jours de suite.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Your {slot} oxygen readings were lower for 3 consecutive days.|Tu saturación de {slot} fue más baja durante 3 días seguidos.|Sua saturação das {slot} foi mais baixa por 3 dias seguidos.|La saturazione tra le {slot} è stata più bassa per 3 giorni di fila.|Entre {slot}, votre saturation était plus basse 3 jours de suite.
최근 3일 평균 {value} · 차이 {diff} · {n}회|Three-day average {value} · Difference {diff} · {n} readings|Media de 3 días: {value} · Diferencia: {diff} · {n} mediciones|Média de 3 dias: {value} · Diferença: {diff} · {n} medições|Media di 3 giorni: {value} · Differenza: {diff} · {n} misurazioni|Moyenne sur 3 jours : {value} · Écart : {diff} · {n} mesures
수면 인사이트|Sleep insight|Tu sueño|Seu sono|Il tuo sonno|Votre sommeil
활동 인사이트|Activity insight|Tu actividad|Sua atividade|La tua attività|Votre activité
{h}시간 {m}분|{h} h {m} min|{h} h {m} min|{h} h {m} min|{h} h {m} min|{h} h {m} min
{n}걸음|{n} steps|{n} pasos|{n} passos|{n} passi|{n} pas
이전 기록보다 {value} 적었어요.|You recorded {value} less than usual.|Registraste {value} menos de lo habitual.|Você registrou {value} a menos que de costume.|Hai registrato {value} in meno del solito.|{value} en moins que d’habitude
이전 기록보다 {value} 많았어요.|You recorded {value} more than usual.|Registraste {value} más de lo habitual.|Você registrou {value} a mais que de costume.|Hai registrato {value} in più del solito.|{value} en plus
비교할 야간 수면 기록이 없어요.|No overnight sleep record is available for comparison.|No hay registros de sueño nocturno para comparar.|Ainda não há registro de sono noturno para comparar.|Non ci sono dati sul sonno notturno da confrontare.|Aucun enregistrement de sommeil nocturne à comparer.
비교할 하루 걸음 기록이 없어요.|No daily step total is available for comparison.|No hay un total diario de pasos para comparar.|Não há um total diário de passos para comparar.|Non c’è un totale giornaliero dei passi da confrontare.|Aucun total quotidien de pas à comparer.
이 날짜에 기록된 {value}|Recorded for this date: {value}|Registro de esta fecha: {value}|Registro desta data: {value}|Dati di questa data: {value}|Enregistré à cette date : {value}
비교에 사용할 앞선 기록이 더 필요해요.|More earlier records are needed to compare.|Hacen falta más registros anteriores para comparar.|São necessários mais registros anteriores para comparar.|Servono più registrazioni precedenti per un confronto.|Il faut davantage d’enregistrements antérieurs pour comparer.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|{n} comparable days in the past 14 · At least 5 needed|{n} días comparables en los 14 anteriores · Mínimo 5|{n} dias comparáveis nos 14 anteriores · Mínimo de 5|{n} giorni confrontabili negli ultimi 14 · Ne servono almeno 5|{n} jours comparables sur les 14 précédents · 5 minimum
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Selected record {value} · Median for {n} earlier days: {baseline}|Registro: {value} · Mediana de {n} días anteriores: {baseline}|Registro: {value} · Mediana de {n} dias anteriores: {baseline}|Dato selezionato: {value} · Mediana di {n} giorni precedenti: {baseline}|Valeur enregistrée : {value} · Médiane sur {n} jours précédents : {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|When planning bedtime, factor in your usual sleep duration and next wake-up time.|Al planificar la hora de acostarte, ten en cuenta cuánto sueles dormir y cuándo debes levantarte.|Ao planejar a hora de dormir, considere sua duração habitual de sono e o horário em que precisa levantar.|Per decidere quando andare a letto, considera la durata abituale del sonno e l’ora in cui dovrai alzarti.|Pour choisir votre heure de coucher, tenez compte de votre durée habituelle de sommeil et de l’heure de votre prochain réveil.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|Compare when you fell asleep and when you woke up to see which changed.|Compara a qué hora te dormiste y a qué hora despertaste para ver cuál cambió.|Compare as horas em que você adormeceu e acordou para ver qual mudou.|Confronta l’ora in cui ti sei addormentato e quella del risveglio per vedere quale è cambiata.|Comparez l’heure d’endormissement et celle du réveil pour voir laquelle a changé.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Choose a day with a similar schedule and compare your step totals.|Elige un día con una rutina parecida y compara el total de pasos.|Escolha um dia com uma rotina parecida e compare o total de passos.|Scegli un giorno con impegni simili e confronta il totale dei passi.|Choisissez une journée au rythme similaire et comparez le nombre de pas.
확인|Confirm|Confirmar|Confirmar|Conferma|Confirmer
동의|I agree|Doy mi consentimiento|Concordo|Acconsento|J’accepte
수락|Accept|Aceptar|Aceitar|Accetta|Accepter
이전 날|Previous day|Día anterior|Dia anterior|Giorno precedente|Jour précédent
다음 날|Next day|Día siguiente|Próximo dia|Giorno successivo|Jour suivant
언어|Language|Idioma|Idioma|Lingua|Langue
시스템 설정 따르기|Follow device settings|Usar el idioma del dispositivo|Usar o idioma do dispositivo|Usa la lingua del dispositivo|Suivre les réglages de l’appareil
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Uses the language set for this app or your phone.|Usa el idioma asignado a esta app o a tu teléfono.|Usa o idioma definido para este app ou para o celular.|Usa la lingua impostata per questa app o per il telefono.|Utilise la langue définie pour cette app ou sur votre téléphone.
언어 설정을 저장하지 못했습니다.|Couldn’t save the language setting.|No se pudo guardar el idioma.|Não foi possível salvar o idioma.|Impossibile salvare la lingua.|Impossible d’enregistrer la langue choisie.
가톨릭|Faith|Fe católica|Fé católica|Fede cattolica|Foi catholique
헬스케어|Health|Salud|Saúde|Salute|Santé
설정|Settings|Ajustes|Configurações|Impostazioni|Réglages
시스템 설정|System settings|Ajustes del sistema|Configurações do sistema|Impostazioni di sistema|Réglages système
개인정보 처리방침|Privacy policy|Política de privacidad|Política de privacidade|Informativa sulla privacy|Politique de confidentialité
서비스 이용약관|Terms of service|Condiciones del servicio|Termos de uso|Termini di servizio|Conditions d’utilisation
문의하기|Contact us|Contacto|Fale conosco|Contattaci|Nous contacter
앱 정보|About the app|Acerca de la app|Sobre o app|Informazioni sull’app|À propos de l’app
버그 신고|Report a problem|Informar de un problema|Relatar um problema|Segnala un problema|Signaler un problème
건강 모니터링 설정|Health monitoring|Monitorización de salud|Monitoramento de saúde|Monitoraggio della salute|Suivi de la santé
배터리·충전 알림|Battery and charging alerts|Avisos de batería y carga|Alertas de bateria e carregamento|Avvisi di batteria e ricarica|Alertes de batterie et de charge
Apple 건강|Apple Health|Salud de Apple|Saúde da Apple|Salute di Apple|Santé d’Apple
펌웨어 업데이트|Firmware update|Actualización del firmware|Atualização de firmware|Aggiornamento firmware|Mise à jour du micrologiciel
측정 범위|Observed range|Rango medido|Faixa medida|Intervallo misurato|Plage observée
일별 측정 범위|Daily ranges|Rangos diarios|Faixas diárias|Intervalli giornalieri|Plages par jour
주별 측정 범위|Weekly ranges|Rangos semanales|Faixas semanais|Intervalli settimanali|Plages par semaine
이전 측정|Previous reading|Medición anterior|Medição anterior|Misurazione precedente|Mesure précédente
다음 측정|Next reading|Siguiente medición|Próxima medição|Misurazione successiva|Mesure suivante
기록된 밤 평균|Average per recorded night|Media por noche registrada|Média por noite registrada|Media per notte registrata|Moyenne par nuit enregistrée
이전 수면 구간|Previous sleep segment|Tramo de sueño anterior|Trecho de sono anterior|Intervallo di sonno precedente|Segment de sommeil précédent
다음 수면 구간|Next sleep segment|Siguiente tramo de sueño|Próximo trecho de sono|Intervallo di sonno successivo|Segment de sommeil suivant
{time}에 일어났어요|You woke up at {time}.|Te despertaste a {time}.|Você acordou {time}.|Il tuo sonno si è concluso {time}.|Votre sommeil s’est terminé à {time}.
MAC 주소|MAC address|Dirección MAC|Endereço MAC|Indirizzo MAC|Adresse MAC
수면 단계|Sleep stages|Fases del sueño|Estágios do sono|Fasi del sonno|Phases du sommeil
최근 측정|Latest reading|Última medición|Última medição|Ultima misurazione|Dernière mesure
심박 인사이트|Heart insight|Perspectiva cardíaca|Análise cardíaca|Lettura del battito|Votre rythme cardiaque
혈중산소 인사이트|Blood oxygen insight|Tus registros de oxígeno|Seus registros de oxigênio|I tuoi dati sull’ossigeno|Votre saturation en oxygène
점|points|puntos|pontos|punti|points
%p|percentage points|puntos porcentuales|pontos percentuais|punti percentuali|points de pourcentage
링 추정 점수|Ring-estimated score|Puntuación estimada por el anillo|Pontuação estimada pelo anel|Punteggio stimato dall’anello|Score estimé par la bague
링 추정 스트레스 점수|Ring-estimated stress score|Puntuación de estrés estimada por el anillo|Pontuação de estresse estimada pelo anel|Punteggio di stress stimato dall’anello|Score de stress estimé par la bague
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Your {slot} average was {diff} above your baseline for those hours.|Tu media de {slot} fue {diff} mayor que tu valor de referencia para esas horas.|Sua média das {slot} ficou {diff} acima da sua referência para esse horário.|La tua media nella fascia {slot} ha superato di {diff} il tuo riferimento per quelle ore.|Entre {slot}, votre moyenne dépassait de {diff} votre valeur habituelle à la même heure.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Your {slot} average was {diff} below your baseline for those hours.|Tu media de {slot} fue {diff} menor que tu valor de referencia para esas horas.|Sua média das {slot} ficou {diff} abaixo da sua referência para esse horário.|La tua media nella fascia {slot} è stata inferiore di {diff} al tuo riferimento per quelle ore.|Entre {slot}, votre moyenne était inférieure de {diff} à votre valeur habituelle à la même heure.
선택일 평균 {value} · 측정 {n}회|Selected day: {value} average · {n} readings|Día seleccionado: media de {value} · {n} mediciones|Dia selecionado: média de {value} · {n} medições|Giorno selezionato: media di {value} · {n} misurazioni|Jour sélectionné : moyenne de {value} · {n} mesures
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Median of {days} earlier daily averages: {value} · {n} readings|Mediana de las medias de {days} días anteriores: {value} · {n} mediciones|Mediana das médias de {days} dias anteriores: {value} · {n} medições|Mediana delle medie di {days} giorni precedenti: {value} · {n} misurazioni|Médiane des moyennes sur {days} jours précédents : {value} · {n} mesures
기록한 {days}일 모두 {late} 평균이 더 높았어요.|The {late} average was higher on all {days} paired days.|La media de {late} fue mayor en los {days} días comparados.|A média das {late} foi maior em todos os {days} dias comparados.|La media nella fascia {late} è stata più alta in tutti i {days} giorni confrontati.|La moyenne de {late} était plus élevée chacun des {days} jours comparés.
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|The {late} average was lower on all {days} paired days.|La media de {late} fue menor en los {days} días comparados.|A média das {late} foi menor em todos os {days} dias comparados.|La media nella fascia {late} è stata più bassa in tutti i {days} giorni confrontati.|La moyenne de {late} était plus basse chacun des {days} jours comparés.
{days}일 중 {n}일, {late} 평균이 더 높았어요.|The {late} average was higher on {n} of {days} paired days.|En {n} de {days} días comparados, la media de {late} fue mayor.|Em {n} dos {days} dias comparados, a média das {late} foi maior.|In {n} giorni su {days}, la media nella fascia {late} è stata più alta.|La moyenne de {late} était plus élevée {n} jours sur {days}.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|The {late} average was lower on {n} of {days} paired days.|En {n} de {days} días comparados, la media de {late} fue menor.|Em {n} dos {days} dias comparados, a média das {late} foi menor.|In {n} giorni su {days}, la media nella fascia {late} è stata più bassa.|La moyenne de {late} était plus basse {n} jours sur {days}.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Median gap on paired days: {diff} · {n} readings|Mediana de las diferencias diarias: {diff} · {n} mediciones|Mediana das diferenças diárias: {diff} · {n} medições|Mediana delle differenze giornaliere: {diff} · {n} misurazioni|Écart médian sur les jours comparés : {diff} · {n} mesures
비교 기록 {dates}|Compared readings: {dates}|Registros comparados: {dates}|Registros comparados: {dates}|Misurazioni confrontate: {dates}|Mesures comparées : {dates}
앱 자동 측정|Automatic app readings|Mediciones automáticas de la app|Medições automáticas do app|Misurazioni automatiche dell’app|Mesures automatiques de l’app
직접 측정|Manual readings|Mediciones manuales|Medições manuais|Misurazioni manuali|Mesures manuelles
오전|AM|Mañana|Manhã|Mattina|Matin
오후|PM|Tarde|Tarde|Pomeriggio|Après-midi
측정 {n}회|Readings: {n}|Mediciones: {n}|Medições: {n}|Misurazioni: {n}|Nombre de mesures : {n}
이 기간의 측정 {n}회로 계산했어요.|Calculated from {n} readings in this period.|Se calculó con {n} mediciones de este periodo.|Calculada com {n} medições deste período.|Calcolata su {n} misurazioni del periodo.|Calculé sur {n} mesures enregistrées pendant cette période.
처음 관측된 시각|First observed|Primer registro|Primeiro registro|Prima rilevazione|Première observation
처음 관측된 기간|First observed in|Primer periodo registrado|Primeiro período registrado|Primo periodo rilevato|Première période observée
측정 요약|Measurement summary|Resumen de mediciones|Resumo das medições|Riepilogo misurazioni|Résumé des mesures
건강 지표|Health metrics|Indicadores de salud|Indicadores de saúde|Indicatori di salute|Indicateurs de santé
일상 기록|Daily records|Registros diarios|Registros diários|Registri quotidiani|Données quotidiennes
기기 관리|Device settings|Ajustes del dispositivo|Configurações do dispositivo|Impostazioni del dispositivo|Réglages de l’appareil
앱 관리|App settings|Ajustes de la aplicación|Configurações do aplicativo|Impostazioni dell’app|Réglages de l’app
건강 요약|Health summary|Resumen de salud|Resumo de saúde|Riepilogo salute|Résumé santé
날짜 선택|Choose a date|Elegir fecha|Escolher data|Scegli la data|Choisir une date
이전 달|Previous month|Mes anterior|Mês anterior|Mese precedente|Mois précédent
다음 달|Next month|Mes siguiente|Próximo mês|Mese successivo|Mois suivant
닫기|Close|Cerrar|Fechar|Chiudi|Fermer
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Connect your ring, then refresh again.|Conecta el anillo y vuelve a actualizar.|Conecte o anel e atualize novamente.|Collega l’anello, poi aggiorna di nuovo.|Connectez votre bague, puis actualisez les données.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Wait for the current ring task to finish, then refresh again.|Espera a que termine la tarea del anillo y vuelve a actualizar.|Aguarde a tarefa do anel terminar e atualize novamente.|Attendi che l’operazione dell’anello finisca, poi aggiorna di nuovo.|Attendez la fin de l’opération en cours sur la bague, puis actualisez les données.
스마트링 기록을 가져오지 못했습니다.|Couldn’t refresh the ring’s history.|No se pudo actualizar el historial del anillo.|Não foi possível atualizar o histórico do anel.|Impossibile aggiornare la cronologia dell’anello.|Impossible d’actualiser l’historique de la bague.
차트|Chart|Gráfico|Gráfico|Grafico|Graphique
뒤로|Back|Atrás|Voltar|Indietro|Retour
저장된 기록을 불러오지 못했어요.|Couldn’t load the saved readings.|No se pudieron cargar los registros guardados.|Não foi possível carregar os registros salvos.|Impossibile caricare le misurazioni salvate.|Impossible de charger les mesures enregistrées.
기록된 현지 시각|Recorded local time|Hora local del registro|Horário local do registro|Ora locale della registrazione|Heure locale de l’enregistrement
이 날짜에 기록된 활동이 없어요.|No activity was recorded on this date.|No hay actividad registrada en esta fecha.|Não há atividade registrada nesta data.|Nessuna attività registrata in questa data.|Aucune activité enregistrée à cette date.
이 날짜의 시간대별 활동 기록이 없어요.|No activity by time was recorded on this date.|No hay registros de actividad por hora en esta fecha.|Não há registros de atividade por horário nesta data.|Non ci sono registrazioni di attività per orario in questa data.|Aucune activité horodatée à cette date.
불러오는 중|Loading|Cargando|Carregando|Caricamento|Chargement
새로고침|Refresh|Actualizar|Atualizar|Aggiorna|Actualiser
기도 기록을 저장하지 못했습니다.|Couldn’t save the prayer session.|No se pudo guardar la oración.|Não foi possível salvar a oração.|Impossibile salvare la preghiera.|Impossible d’enregistrer la séance de prière.
기록 시작|Start recording|Iniciar registro|Iniciar registro|Avvia registrazione|Démarrer l’enregistrement
기록 마치기|Finish recording|Finalizar registro|Concluir registro|Termina registrazione|Arrêter l’enregistrement
1단 추가|Add one decade|Añadir una decena|Adicionar uma dezena|Aggiungi una decina|Ajouter une dizaine
스마트링 연결|Connect your ring|Conectar el anillo|Conectar o anel|Collega l’anello|Connectez votre bague
스마트링|Smart ring|Anillo inteligente|Anel inteligente|Anello smart|Bague connectée
연결하기|Connect|Conectar|Conectar|Collega|Connecter
연결 끊기|Disconnect|Desconectar|Desconectar|Disconnetti|Déconnecter
스마트링 연결을 끊었습니다.|Ring disconnected.|Anillo desconectado.|Anel desconectado.|Anello disconnesso.|Bague déconnectée.
스마트링 검색 중|Looking for rings|Buscando anillos|Buscando anéis|Ricerca degli anelli|Recherche de bagues
스마트링 연결 중|Connecting to your ring|Conectando el anillo|Conectando o anel|Connessione all’anello|Connexion à votre bague
연결 준비 중|Preparing to connect|Preparando la conexión|Preparando a conexão|Preparazione della connessione|Préparation de la connexion
이전 연결 정리가 끝나면 자동으로 연결해요.|We’ll connect automatically once the previous connection has closed.|Nos conectaremos automáticamente al cerrar la conexión anterior.|A conexão será automática assim que a anterior for encerrada.|La connessione partirà automaticamente dopo la chiusura di quella precedente.|La connexion se fera automatiquement après la fermeture de la précédente.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|We couldn’t close the previous connection. Try again in a moment.|No se pudo cerrar la conexión anterior. Vuelve a intentarlo en un momento.|Não foi possível encerrar a conexão anterior. Tente novamente daqui a pouco.|Non è stato possibile chiudere la connessione precedente. Riprova tra poco.|Impossible de fermer la connexion précédente. Réessayez dans un instant.
스마트링을 찾았어요|Ring found|Anillo localizado|Anel encontrado|Anello trovato|Bague détectée
탐색을 마쳤어요|Search complete|Búsqueda finalizada|Busca concluída|Ricerca completata|Recherche terminée
주변 기기 탐색|Nearby devices|Dispositivos cercanos|Dispositivos próximos|Dispositivi vicini|Appareils à proximité
스마트링 검색 오류|Ring scan error|Error de búsqueda del anillo|Erro na busca do anel|Errore nella ricerca dell’anello|Erreur de recherche de bagues
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|The scan did not confirm completion. Scan again.|No se pudo confirmar el fin de la búsqueda. Vuelve a buscar.|Não foi possível confirmar o fim da busca. Busque novamente.|Non è stato possibile confermare la fine della ricerca. Riprova.|La fin de la recherche n’a pas été confirmée. Relancez la recherche.
주변 기기 UUID|Peripheral UUID|UUID del periférico|UUID do periférico|UUID della periferica|UUID du périphérique
기기 ID|Device ID|ID del dispositivo|ID do dispositivo|ID del dispositivo|Identifiant de l’appareil
연결할 스마트링을 선택해 주세요|Choose the ring to connect|Elige el anillo que quieres conectar|Escolha o anel que deseja conectar|Scegli l’anello da collegare|Choisissez la bague à connecter
탐색 중|Scanning|Buscando|Buscando|Ricerca in corso|Recherche en cours
다시 탐색|Scan again|Buscar de nuevo|Buscar novamente|Cerca di nuovo|Relancer la recherche
주변 스마트링을 찾고 있어요|Looking for nearby rings…|Buscando anillos cercanos…|Buscando anéis por perto…|Ricerca di anelli nelle vicinanze…|Recherche de bagues à proximité…
아직 발견된 스마트링이 없어요|No rings found yet.|Aún no se han encontrado anillos.|Nenhum anel encontrado ainda.|Non è stato ancora trovato alcun anello.|Aucune bague détectée pour le moment.
최근 연결한 기기|Recently connected|Conectado recientemente|Conectado recentemente|Collegato di recente|Connexion récente
최근 연결된 기기|Recently connected|Conectado recientemente|Conectado recentemente|Collegato di recente|Connexion récente
연결됨|Connected|Conectado|Conectado|Collegato|Connecté
연결된 스마트링|Connected ring|Anillo conectado|Anel conectado|Anello collegato|Bague connectée
연결된 스마트링 없음|No ring connected|Ningún anillo conectado|Nenhum anel conectado|Nessun anello collegato|Aucune bague connectée
자동 재연결 대기|Waiting to reconnect|En espera de reconexión|Aguardando reconexão|In attesa di riconnessione|En attente de reconnexion
(이름 없음)|(Unnamed device)|(Dispositivo sin nombre)|(Dispositivo sem nome)|(Dispositivo senza nome)|(Appareil sans nom)
유효한 기기 주소가 없습니다.|This device has no valid address.|Este dispositivo no tiene una dirección válida.|Este dispositivo não tem um endereço válido.|Questo dispositivo non ha un indirizzo valido.|Cet appareil n’a pas d’adresse valide.
스마트링과 연결하고 있어요|Connecting to your ring…|Conectando el anillo…|Conectando o anel…|Connessione all’anello…|Connexion à votre bague…
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Keep the ring nearby and wait a moment.|Mantén el anillo cerca y espera un momento.|Mantenha o anel por perto e aguarde um momento.|Tieni l’anello vicino e attendi un momento.|Gardez la bague à proximité et patientez un instant.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|You can view your health data once connected.|Podrás ver tus datos de salud cuando se complete la conexión.|Você poderá ver seus dados de saúde assim que o anel se conectar.|Potrai vedere i tuoi dati sulla salute appena l’anello si collega.|Vos données de santé seront disponibles dès que la bague sera connectée.
로그아웃|Sign out|Cerrar sesión|Sair|Esci|Se déconnecter
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Allow notifications in your phone settings.|Permite las notificaciones en los ajustes del teléfono.|Permita as notificações nas configurações do celular.|Consenti le notifiche nelle impostazioni del telefono.|Autorisez les notifications dans les réglages de votre téléphone.
블루투스를 켠 뒤 다시 검색해 주세요.|Turn on Bluetooth and scan again.|Activa Bluetooth y vuelve a buscar.|Ative o Bluetooth e busque novamente.|Attiva il Bluetooth e ripeti la ricerca.|Activez le Bluetooth, puis relancez la recherche.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Allow Bluetooth for this app in Settings.|Permite el acceso de esta app a Bluetooth en Ajustes.|Permita que este app use o Bluetooth nas Configurações.|Consenti a questa app di usare il Bluetooth nelle Impostazioni.|Autorisez cette app à utiliser le Bluetooth dans les réglages.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|This device doesn’t support Bluetooth ring connections.|Este dispositivo no admite la conexión por Bluetooth con el anillo.|Este dispositivo não é compatível com a conexão Bluetooth ao anel.|Questo dispositivo non supporta la connessione Bluetooth all’anello.|Cet appareil ne permet pas de connecter une bague par Bluetooth.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Bluetooth isn’t ready yet. Scan again.|Bluetooth aún no está disponible. Vuelve a buscar.|O Bluetooth ainda não está pronto. Busque novamente.|Il Bluetooth non è ancora pronto. Ripeti la ricerca.|Le Bluetooth n’est pas encore prêt. Relancez la recherche.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Couldn’t start the scan. Check Bluetooth and try again.|No se pudo iniciar la búsqueda. Comprueba Bluetooth y vuelve a intentarlo.|Não foi possível iniciar a busca. Verifique o Bluetooth e tente novamente.|Impossibile avviare la ricerca. Controlla il Bluetooth e riprova.|Impossible de lancer la recherche. Vérifiez le Bluetooth et réessayez.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|Allow nearby device access in Settings.|Permite el acceso a dispositivos cercanos en Ajustes.|Permita o acesso a dispositivos próximos nas Configurações.|Consenti l’accesso ai dispositivi vicini nelle Impostazioni.|Autorisez l’accès aux appareils à proximité dans les réglages.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Allow location access to scan for rings.|Permite el acceso a la ubicación para buscar el anillo.|Permita o acesso à localização para buscar o anel.|Consenti l’accesso alla posizione per cercare l’anello.|Autorisez l’accès à la localisation pour rechercher des bagues.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Allow Bluetooth and nearby device access, then try again.|Permite Bluetooth y el acceso a dispositivos cercanos y vuelve a intentarlo.|Permita Bluetooth e o acesso a dispositivos próximos e tente novamente.|Consenti l’accesso al Bluetooth e ai dispositivi vicini, poi riprova.|Autorisez le Bluetooth et l’accès aux appareils à proximité, puis réessayez.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|Turn on location services and allow access, then try again.|Activa la ubicación, concede el permiso y vuelve a intentarlo.|Ative a localização, conceda a permissão e tente novamente.|Attiva la localizzazione, concedi l’accesso e riprova.|Activez la localisation et autorisez l’accès, puis réessayez.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Couldn’t scan for devices. Check your Bluetooth permissions.|No se pudieron buscar dispositivos. Revisa los permisos de Bluetooth.|Não foi possível buscar dispositivos. Verifique as permissões de Bluetooth.|Impossibile cercare dispositivi. Controlla i permessi Bluetooth.|Impossible de rechercher les appareils. Vérifiez les autorisations Bluetooth.
연결에 실패했습니다. 다시 시도해 주세요.|Couldn’t connect. Try again.|No se pudo conectar. Vuelve a intentarlo.|Não foi possível conectar. Tente novamente.|Impossibile collegarsi. Riprova.|Impossible de se connecter. Réessayez.
연결에 실패했습니다. 다시 검색해 주세요.|Couldn’t connect. Scan again.|No se pudo conectar. Vuelve a buscar.|Não foi possível conectar. Busque novamente.|Impossibile collegarsi. Ripeti la ricerca.|Impossible de se connecter. Relancez la recherche.
최신 데이터를 동기화하고 있습니다…|Syncing the latest data…|Sincronizando los datos más recientes…|Sincronizando os dados mais recentes…|Sincronizzazione dei dati più recenti…|Synchronisation des dernières données…
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|No ring connected. Connect your ring to see the latest data.|No hay ningún anillo conectado. Conéctalo para ver los últimos datos.|Nenhum anel conectado. Conecte o anel para ver os dados mais recentes.|Nessun anello collegato. Collegalo per vedere i dati più recenti.|Aucune bague connectée. Connectez votre bague pour voir les dernières données.
심박수|Heart rate|Frecuencia cardíaca|Frequência cardíaca|Frequenza cardiaca|Fréquence cardiaque
혈중 산소 포화도|Blood oxygen|Oxígeno en sangre|Oxigênio no sangue|Ossigeno nel sangue|Saturation en oxygène
혈중산소포화도|Blood oxygen|Oxígeno en sangre|Oxigênio no sangue|Ossigeno nel sangue|Saturation en oxygène
혈중산소|Blood oxygen|Oxígeno en sangre|Oxigênio no sangue|Ossigeno nel sangue|Saturation en oxygène
산소포화도|Blood oxygen|Oxígeno en sangre|Oxigênio no sangue|Ossigeno nel sangue|Saturation en oxygène
스트레스|Stress|Estrés|Estresse|Stress|Stress
수면|Sleep|Sueño|Sono|Sonno|Sommeil
활동|Activity|Actividad|Atividade|Attività|Activité
걸음수|Steps|Pasos|Passos|Passi|Pas
걸음|steps|pasos|passos|passi|pas
거리|Distance|Distancia|Distância|Distanza|Distance
칼로리|Calories|Calorías|Calorias|Calorie|Calories
배터리|Battery|Batería|Bateria|Batteria|Batterie
충전 중|Charging|Cargando|Carregando|In carica|En charge
배터리 조회 중…|Checking battery…|Consultando la batería…|Consultando a bateria…|Controllo della batteria…|Vérification de la batterie…
배터리 —|Battery —|Batería —|Bateria —|Batteria —|Batterie —
데이터 없음|No data|Sin datos|Sem dados|Nessun dato|Aucune donnée
측정 데이터 없음|No measurements yet|Aún no hay mediciones|Ainda não há medições|Nessuna misurazione|Aucune mesure
수면 데이터 없음|No sleep data|Sin datos de sueño|Sem dados de sono|Nessun dato sul sonno|Aucune donnée de sommeil
지난 밤 수면 없음|No sleep recorded last night|No hay datos de sueño de anoche|Sem registro de sono da última noite|Nessun dato sul sonno della notte scorsa|Aucune donnée de sommeil pour la nuit dernière
불러오기 오류|Couldn’t load data|No se pudieron cargar los datos|Não foi possível carregar os dados|Impossibile caricare i dati|Impossible de charger les données
대기 중|Waiting…|En espera…|Aguardando…|In attesa…|En attente…
방금 전|Just now|Ahora mismo|Agora mesmo|Proprio ora|À l’instant
오늘|Today|Hoy|Hoje|Oggi|Aujourd’hui
평균|Average|Media|Média|Media|Moyenne
최소|Min|Mín.|Mín.|Min|Minimum
최대|Max|Máx.|Máx.|Max|Maximum
수면 점수|Sleep score|Puntuación de sueño|Pontuação do sono|Punteggio del sonno|Score de sommeil
점수|points|puntos|pontos|punti|points
얕은 수면|Light sleep|Sueño ligero|Sono leve|Sonno leggero|Sommeil léger
렘 수면|REM sleep|Sueño REM|Sono REM|Sonno REM|Sommeil paradoxal
깊은 수면|Deep sleep|Sueño profundo|Sono profundo|Sonno profondo|Sommeil profond
깸|Awake|Despierto|Acordado|Sveglio|Éveil
깨어|Awake|Despierto|Acordado|Sveglio|Éveil
깊은|Deep|Profundo|Profundo|Profondo|Profond
얕은|Light|Ligero|Leve|Leggero|Léger
안정|Normal|Normal|Normal|Nella norma|Normal
주의|Caution|Precaución|Atenção|Attenzione|Attention
경고|Warning|Advertencia|Alerta|Avviso|Avertissement
위험|High risk|Riesgo alto|Risco alto|Rischio elevato|Risque élevé
심각|Critical|Crítico|Crítico|Critico|Critique
80% 미만 주의|Below 80% · caution|Por debajo del 80 % · precaución|Abaixo de 80% · atenção|Sotto l’80% · attenzione|Moins de 80 % · attention
80% 미만 · 주의|Below 80% · caution|Por debajo del 80 % · precaución|Abaixo de 80% · atenção|Sotto l’80% · attenzione|Moins de 80 % · attention
90% 이상|90% and above|90 % o más|90% ou mais|90% o più|90 % ou plus
1일|1 day|1 día|1 dia|1 giorno|1 jour
1주|1 week|1 semana|1 semana|1 settimana|1 semaine
1개월|1 month|1 mes|1 mês|1 mese|1 mois
3개월|3 months|3 meses|3 meses|3 mesi|3 mois
측정하기|Measure|Medir|Medir|Misura|Mesurer
실시간 데이터|Live data|Datos en tiempo real|Dados em tempo real|Dati in tempo reale|Données en direct
측정이 끝날 때까지 손가락을 가만히 두세요.|Keep your finger still until the measurement finishes.|Mantén el dedo quieto hasta que termine la medición.|Mantenha o dedo imóvel até a medição terminar.|Tieni il dito fermo fino alla fine della misurazione.|Gardez le doigt immobile.
측정 중 받은 값|Reading received|Lectura recibida|Leitura recebida|Valore ricevuto|Valeur reçue
동기화 대기 중|Waiting for sync|Esperando la sincronización|Aguardando a sincronização|In attesa della sincronizzazione|Synchro en cours
동기화가 끝나면 자동으로 측정해요.|Measurement starts automatically when sync finishes.|La medición empezará al terminar la sincronización.|A medição começa assim que a sincronização terminar.|La misurazione inizierà quando la sincronizzazione sarà completata.|La mesure démarre à la fin de la synchro.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Sync is still running. Try again when it finishes.|La sincronización sigue en curso. Vuelve a medir cuando termine.|A sincronização ainda está em andamento. Tente medir quando ela terminar.|La sincronizzazione è ancora in corso. Riprova al termine.|La synchronisation est toujours en cours. Réessayez quand elle sera terminée.
측정 준비 중|Preparing measurement|Preparando la medición|Preparando a medição|Preparazione della misurazione|Préparation de la mesure
블루투스 연결됨 · 측정 준비 중|Bluetooth connected · Preparing measurement|Bluetooth conectado · Preparando la medición|Bluetooth conectado · Preparando a medição|Bluetooth connesso · Preparazione della misurazione|Bluetooth connecté · Préparation de la mesure
링이 준비되면 측정을 시작해요.|Measurement starts when the ring is ready.|La medición empezará cuando el anillo esté listo.|A medição começa quando o anel estiver pronto.|La misurazione inizierà quando l’anello sarà pronto.|La mesure démarrera quand la bague sera prête.
측정 중…|Measuring…|Midiendo…|Medindo…|Misurazione…|Mesure en cours…
측정 완료|Measurement complete|Medición finalizada|Medição concluída|Misurazione completata|Mesure terminée
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Your ring isn’t connected. Check the connection in Settings.|El anillo no está conectado. Revisa la conexión en Ajustes.|O anel não está conectado. Verifique a conexão nas Configurações.|L’anello non è collegato. Controlla la connessione nelle Impostazioni.|Votre bague n’est pas connectée. Vérifiez la connexion dans les réglages.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Wait until your ring is connected and ready, then try again.|Espera a que el anillo esté conectado y listo, y vuelve a intentarlo.|Aguarde até que o anel esteja conectado e pronto e tente novamente.|Attendi che l’anello sia collegato e pronto, poi riprova.|Attendez que votre bague soit connectée et prête, puis réessayez.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Measuring blood oxygen…\nKeep your finger still for about 20–40 seconds.|Midiendo el oxígeno en sangre…\nMantén el dedo quieto unos 20–40 segundos.|Medindo o oxigênio no sangue…\nMantenha o dedo imóvel por cerca de 20 a 40 segundos.|Misurazione dell’ossigeno nel sangue…\nTieni il dito fermo per circa 20–40 secondi.|Mesure de la saturation en oxygène…\nGardez le doigt immobile pendant 20 à 40 secondes environ.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Measuring heart rate…\nKeep your finger still for about 10–30 seconds.|Midiendo la frecuencia cardíaca…\nMantén el dedo quieto unos 10–30 segundos.|Medindo a frequência cardíaca…\nMantenha o dedo imóvel por cerca de 10 a 30 segundos.|Misurazione della frequenza cardiaca…\nTieni il dito fermo per circa 10–30 secondi.|Mesure de la fréquence cardiaque…\nGardez le doigt immobile pendant 10 à 30 secondes environ.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Measuring stress…\nKeep your finger still for about 20–40 seconds.|Midiendo el estrés…\nMantén el dedo quieto unos 20–40 segundos.|Medindo o estresse…\nMantenha o dedo imóvel por cerca de 20 a 40 segundos.|Misurazione dello stress…\nTieni il dito fermo per circa 20–40 secondi.|Mesure du stress…\nGardez le doigt immobile pendant 20 à 40 secondes environ.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Measuring stress…\nWear the ring snugly and keep your finger still for about 20–60 seconds.|Midiendo el estrés…\nAjusta bien el anillo y mantén el dedo quieto unos 20–60 segundos.|Medindo o estresse…\nAjuste bem o anel e mantenha o dedo imóvel por cerca de 20 a 60 segundos.|Misurazione dello stress…\nFai aderire bene l’anello e tieni il dito fermo per circa 20–60 secondi.|Mesure du stress…\nPortez la bague bien ajustée et gardez le doigt immobile pendant 20 à 60 secondes environ.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Couldn’t complete the measurement. Try again in a moment.|No se pudo completar la medición. Vuelve a intentarlo en un momento.|Não foi possível concluir a medição. Tente novamente em instantes.|Impossibile completare la misurazione. Riprova tra poco.|Impossible de terminer la mesure. Réessayez dans un instant.
심박수 자동 측정 간격|Automatic heart rate interval|Intervalo automático de frecuencia cardíaca|Intervalo automático da frequência cardíaca|Intervallo automatico della frequenza cardiaca|Intervalle de mesure automatique de la fréquence cardiaque
기본값 60분|Default: 60 min|Valor predeterminado: 60 min|Padrão: 60 min|Predefinito: 60 min|Par défaut : 60 min
기본 60분 (장치 확인 전)|Default: 60 min (not yet confirmed)|60 min por defecto (sin confirmar)|Padrão de 60 min (a confirmar)|60 min predefiniti (da confermare)|Par défaut : 60 min (à confirmer)
60분 고정 (장치 확인 전)|Fixed at 60 min (not yet confirmed)|Fijo en 60 min (sin confirmar)|Fixo em 60 min (a confirmar)|Fisso a 60 min (da confermare)|Fixe : 60 min (à confirmer)
걸음수 · 수면 · 활동|Steps, sleep, and activity|Pasos, sueño y actividad|Passos, sono e atividade|Passi, sonno e attività|Pas, sommeil et activité
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|The ring doesn’t expose on/off controls for these items.|El anillo no ofrece controles para activar o desactivar estas funciones.|O anel não oferece controles para ativar ou desativar esses itens.|L’anello non offre comandi per attivare o disattivare queste funzioni.|La bague ne permet pas d’activer ou de désactiver ces éléments.
장치 설정 다시 읽기|Reload ring settings|Volver a leer los ajustes del anillo|Ler novamente as configurações do anel|Rileggi le impostazioni dell’anello|Recharger les réglages de la bague
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Check that your ring is connected, or wait for the current task to finish.|Comprueba la conexión del anillo o espera a que termine la tarea actual.|Verifique a conexão do anel ou aguarde a conclusão da tarefa atual.|Controlla che l’anello sia collegato o attendi che l’operazione finisca.|Vérifiez que votre bague est connectée ou attendez la fin de l’opération en cours.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|The ring connection changed. Try again.|Ha cambiado la conexión del anillo. Vuelve a intentarlo.|A conexão do anel mudou. Tente novamente.|La connessione dell’anello è cambiata. Riprova.|La connexion à la bague a changé. Réessayez.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|The ring didn’t apply the change. Reload its settings.|El anillo no aplicó el cambio. Vuelve a leer sus ajustes.|O anel não aplicou a alteração. Leia novamente as configurações.|L’anello non ha applicato la modifica. Rileggi le impostazioni.|La bague n’a pas appliqué la modification. Rechargez ses réglages.
묵주기도|Rosary|Rosario|Terço|Rosario|Chapelet
반지로 기도 단수를 기록하세요.|Count decades with your ring.|Cuenta las decenas con tu anillo.|Conte as dezenas com seu anel.|Conta le decine con il tuo anello.|Comptez les dizaines avec votre bague.
묵주기도 단수기도|Pray the Rosary and count decades|Reza el rosario y cuenta las decenas|Reze o terço e conte as dezenas|Recita il rosario e conta le decine|Priez le chapelet et comptez les dizaines
가톨릭정보|Catholic resources|Recursos católicos|Recursos católicos|Risorse cattoliche|Ressources catholiques
가톨릭 정보|Catholic resources|Recursos católicos|Recursos católicos|Risorse cattoliche|Ressources catholiques
매일미사·성경·성가 등 모아보기|Daily Mass, Scripture, and hymns|Misa diaria, Biblia y cantos|Missa diária, Bíblia e cânticos|Messa quotidiana, Bibbia e canti|Messe du jour, Écriture et chants
오늘의 신비|Today’s mysteries|Misterios de hoy|Mistérios de hoje|Misteri di oggi|Mystères du jour
오늘의 묵상과 성경 구절|Reflections and Scripture for today|Reflexiones y lecturas de hoy|Reflexões e leituras de hoje|Riflessioni e letture di oggi|Méditations et Écriture du jour
오늘의 묵상|Today’s reflection|Reflexión de hoy|Reflexão de hoje|Riflessione di oggi|Méditation du jour
기도 기록|Prayer history|Historial de oración|Histórico de orações|Cronologia delle preghiere|Historique des prières
묵주기도 통계와 기록|Rosary history and statistics|Historial y estadísticas del rosario|Histórico e estatísticas do terço|Cronologia e statistiche del rosario|Historique et statistiques du chapelet
묵주기도 통계|Rosary statistics|Estadísticas del rosario|Estatísticas do terço|Statistiche del rosario|Statistiques du chapelet
단|decades|decenas|dezenas|decine|dizaines
봉헌하기|Offer prayers|Ofrecer oraciones|Oferecer orações|Offri le preghiere|Offrir des prières
WYD 봉헌하기|Offer prayers for WYD|Ofrecer oraciones por la JMJ|Oferecer orações pela JMJ|Offri le preghiere per la GMG|Offrir des prières pour les JMJ
취소|Cancel|Cancelar|Cancelar|Annulla|Annuler
기도 기록을 먼저 마쳐 주세요.|Finish recording your prayers first.|Termina primero de registrar la oración.|Conclua primeiro o registro da oração.|Termina prima la registrazione della preghiera.|Terminez d’abord l’enregistrement de votre prière.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|There are no prayers to offer yet. Record a prayer first.|Aún no hay oraciones para ofrecer. Registra primero una oración.|Ainda não há orações para oferecer. Registre uma oração primeiro.|Non ci sono ancora preghiere da offrire. Registra prima una preghiera.|Vous n’avez pas encore de prière à offrir. Enregistrez-en une.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Couldn’t send your prayer offering. Try again.|No se pudo enviar tu ofrenda de oración. Vuelve a intentarlo.|Não foi possível enviar sua oferta de oração. Tente novamente.|Impossibile inviare l’offerta di preghiera. Riprova.|Impossible d’envoyer votre offrande de prière. Réessayez.
봉헌 처리 중 오류가 발생했습니다.|Couldn’t send your prayer offering.|No se pudo enviar tu ofrenda de oración.|Não foi possível enviar sua oferta de oração.|Impossibile inviare l’offerta di preghiera.|Impossible d’envoyer votre offrande de prière.
스마트링 연결 후 기록을 시작해 주세요.|Connect your ring before you start recording.|Conecta el anillo antes de empezar a registrar.|Conecte o anel antes de começar a registrar.|Collega l’anello prima di iniziare a registrare.|Connectez la bague avant de démarrer l’enregistrement.
기록을 중단하시려면 클릭하세요.|Tap to stop recording.|Toca para dejar de registrar.|Toque para parar de registrar.|Tocca per interrompere la registrazione.|Touchez pour arrêter l’enregistrement.
기록을 시작하시려면 클릭하세요.|Tap to start recording.|Toca para empezar a registrar.|Toque para começar a registrar.|Tocca per iniziare a registrare.|Touchez pour démarrer l’enregistrement.
미사 · 말씀|Mass and Scripture|Misa y Escritura|Missa e Escritura|Messa e Scrittura|Messe et Écriture
매일미사|Daily Mass|Misa diaria|Missa diária|Messa quotidiana|Messe du jour
오늘의 전례와 복음|Today’s liturgy and Gospel|Liturgia y Evangelio de hoy|Liturgia e Evangelho de hoje|Liturgia e Vangelo di oggi|Liturgie et Évangile du jour
가톨릭 성경|Catholic Bible|Biblia católica|Bíblia católica|Bibbia cattolica|Bible catholique
한국천주교회 공식 성경|Official Bible of the Catholic Church in Korea (Korean)|Biblia oficial de la Iglesia católica de Corea (en coreano)|Bíblia oficial da Igreja Católica da Coreia (em coreano)|Bibbia ufficiale della Chiesa cattolica in Corea (in coreano)|Bible officielle de l’Église catholique en Corée (en coréen)
가톨릭 성가|Catholic hymns|Cantos católicos|Cânticos católicos|Canti cattolici|Chants catholiques
전례 성가 모음|Collection of liturgical hymns|Colección de cantos litúrgicos|Coletânea de cânticos litúrgicos|Raccolta di canti liturgici|Recueil de chants liturgiques
기도 · 묵상|Prayer and reflection|Oración y meditación|Oração e meditação|Preghiera e meditazione|Prière et méditation
기도문|Prayers|Oraciones|Orações|Preghiere|Prières
교회 기도문 모음|A collection of Catholic prayers|Colección de oraciones católicas|Coletânea de orações católicas|Raccolta di preghiere cattoliche|Recueil de prières catholiques
거룩한 독서|Spiritual reading|Lectura espiritual|Leitura espiritual|Lettura spirituale|Lecture spirituelle
영성 독서 플레이리스트|Spiritual reading playlist|Lista de lecturas espirituales|Lista de leituras espirituais|Playlist di letture spirituali|Sélection de lectures spirituelles
미디어 · 커뮤니티|Media and community|Medios y comunidad|Mídia e comunidade|Media e comunità|Médias et communauté
평화방송(PBC)|Peace Broadcasting (PBC)|Peace Broadcasting (PBC)|Peace Broadcasting (PBC)|Peace Broadcasting (PBC)|Peace Broadcasting (PBC)
가톨릭 공영방송|Catholic broadcaster|Radiodifusión católica|Emissora católica|Emittente cattolica|Média catholique
세계 청년의 날 커뮤니티|World Youth Day community|Comunidad de la Jornada Mundial de la Juventud|Comunidade da Jornada Mundial da Juventude|Comunità della Giornata Mondiale della Gioventù|Communauté des Journées mondiales de la jeunesse
매일미사·성경·성가·기도문을 한곳에서|Daily Mass, Scripture, hymns, and prayers in one place|Misa diaria, Biblia, cantos y oraciones en un solo lugar|Missa diária, Bíblia, cânticos e orações em um só lugar|Messa quotidiana, Bibbia, canti e preghiere in un unico posto|La messe du jour, les textes bibliques, les chants et les prières au même endroit
WYD 커뮤니티|WYD community|Comunidad JMJ|Comunidade JMJ|Comunità GMG|Communauté des JMJ
WYD 커뮤니티 기능은 준비 중입니다.|The WYD community is coming soon.|La comunidad de la JMJ estará disponible próximamente.|A comunidade da JMJ estará disponível em breve.|La comunità della GMG sarà disponibile a breve.|La communauté des JMJ sera bientôt disponible.
''';

const _moreMessages = r'''
연결된 반지의 버전을 확인하는 중입니다.|Checking your ring’s firmware…|Comprobando el firmware del anillo…|Verificando o firmware do anel…|Controllo del firmware dell’anello…|Vérification du micrologiciel de la bague…
반지 버전 확인 중|Checking ring firmware|Comprobando el firmware del anillo|Verificando o firmware do anel|Controllo del firmware dell’anello|Vérifier le micrologiciel
반지 업데이트|Ring update|Actualización del anillo|Atualização do anel|Aggiornamento dell’anello|Mise à jour de la bague
공식 업데이트 확인|Check for an official update|Buscar una actualización oficial|Buscar atualização oficial|Cerca un aggiornamento ufficiale|Rechercher une mise à jour officielle
공식 펌웨어를 확인하고 있어요.|Checking for official firmware…|Buscando firmware oficial…|Buscando o firmware oficial…|Ricerca del firmware ufficiale…|Recherche du micrologiciel officiel…
설치할 새 버전이 있어요.|A new version is ready to install.|Hay una nueva versión disponible para instalar.|Uma nova versão está disponível para instalação.|È disponibile una nuova versione da installare.|Une nouvelle version est prête à être installée.
이 반지는 최신 버전이에요.|Your ring is up to date.|Tu anillo ya está actualizado.|Seu anel já está atualizado.|Il tuo anello è già aggiornato.|Votre bague est à jour.
공식 펌웨어를 내려받고 확인하고 있어요.|Downloading and checking the official firmware…|Descargando y verificando el firmware oficial…|Baixando e verificando o firmware oficial…|Download e verifica del firmware ufficiale…|Téléchargement et vérification du micrologiciel officiel…
반지에 펌웨어를 전송하고 있어요.|Transferring firmware to your ring…|Transfiriendo el firmware a tu anillo…|Transferindo o firmware para o anel…|Trasferimento del firmware all’anello…|Transfert du micrologiciel vers votre bague…
반지가 다시 연결되면 설치된 버전을 확인해요.|We’ll check the installed version when your ring reconnects.|Comprobaremos la versión instalada cuando el anillo vuelva a conectarse.|Vamos verificar a versão instalada quando o anel se reconectar.|Verificheremo la versione installata quando l’anello si riconnetterà.|La version installée sera vérifiée dès que la bague sera reconnectée.
새 펌웨어 버전을 확인했어요.|The new firmware version is installed and verified.|Ya comprobamos que el anillo tiene la nueva versión del firmware.|Confirmamos que o anel está com a nova versão do firmware.|Abbiamo verificato che sull’anello è installata la nuova versione del firmware.|La nouvelle version du micrologiciel est bien installée sur la bague.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Couldn’t check for an update. Check the connection and the manufacturer’s firmware details.|No se pudo comprobar si hay una actualización. Revisa la conexión y la información del firmware del fabricante.|Não foi possível verificar se há uma atualização. Confira a conexão e as informações do firmware do fabricante.|Impossibile verificare la disponibilità di un aggiornamento. Controlla la connessione e le informazioni sul firmware del produttore.|Impossible de vérifier si une mise à jour est disponible. Vérifiez la connexion et les informations du fabricant sur le micrologiciel.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Couldn’t confirm the installation. Reconnect your ring and check the installed version. Don’t reinstall the update.|No se pudo confirmar la instalación. Vuelve a conectar el anillo y comprueba la versión instalada. No vuelvas a instalar la actualización.|Não foi possível confirmar a instalação. Reconecte o anel e verifique a versão instalada. Não reinstale a atualização.|Impossibile confermare l’installazione. Ricollega l’anello e verifica la versione installata. Non reinstallare l’aggiornamento.|Impossible de confirmer l’installation. Reconnectez la bague et vérifiez la version installée. Ne réinstallez pas la mise à jour.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Try again when the ring finishes its current task.|Vuelve a intentarlo cuando el anillo termine la tarea en curso.|Tente novamente quando o anel terminar a tarefa em andamento.|Riprova quando l’anello avrà terminato l’operazione in corso.|Réessayez une fois l’opération en cours sur la bague terminée.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|This app doesn’t include the update module your device needs.|Esta aplicación no incluye el módulo de actualización que necesita tu dispositivo.|Este app não inclui o módulo de atualização necessário para este dispositivo.|Questa app non include il modulo di aggiornamento richiesto dal dispositivo.|Cette application ne contient pas le module de mise à jour nécessaire à votre appareil.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|Charge your ring to at least 50% before updating.|Carga el anillo al menos al 50 % antes de actualizarlo.|Carregue o anel até pelo menos 50% antes de atualizar.|Prima di aggiornare, carica la batteria dell’anello almeno al 50%.|Chargez la bague à au moins 50 % avant la mise à jour.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Once installation starts, it can’t be canceled. Keep the app open and your ring near your phone.|Una vez iniciada la instalación, no se puede cancelar. Mantén la aplicación abierta y el anillo cerca del teléfono.|Depois de iniciada, a instalação não pode ser cancelada. Mantenha o app aberto e o anel perto do celular.|Una volta avviata, l’installazione non può essere annullata. Tieni aperta l’app e lascia l’anello vicino al telefono.|Une fois lancée, l’installation ne peut plus être annulée. Gardez l’application ouverte et la bague près du téléphone.
설치할 버전|Version to install|Versión que se instalará|Versão a instalar|Versione da installare|Version à installer
설치된 버전 확인|Check installed version|Comprobar versión instalada|Verificar versão instalada|Verifica la versione installata|Vérifier la version installée
설치 전 확인|Before you install|Antes de instalar|Antes de instalar|Prima di installare|Avant l’installation
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Installation was rejected. Check the ring’s status and the update module.|Se rechazó la instalación. Revisa el estado del anillo y el módulo de actualización.|A instalação foi recusada. Confira o estado do anel e o módulo de atualização.|L’installazione è stata rifiutata. Controlla lo stato dell’anello e il modulo di aggiornamento.|L’installation a été refusée. Vérifiez l’état de la bague et le module de mise à jour.
반지 소프트웨어|Ring software|Software del anillo|Software do anel|Software dell’anello|Logiciel de la bague
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|No newer official update is available for this ring.|No hay una actualización oficial más reciente disponible para este anillo.|Não há uma atualização oficial mais recente disponível para este anel.|Per questo anello non sono disponibili aggiornamenti ufficiali più recenti.|Aucune mise à jour officielle plus récente n’est disponible pour cette bague.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Other ring features are unavailable until we confirm the installation result. If you still can’t verify the version, contact customer support.|Las demás funciones del anillo no estarán disponibles hasta que confirmemos el resultado de la instalación. Si sigue sin ser posible comprobar la versión, ponte en contacto con atención al cliente.|Os outros recursos do anel ficam indisponíveis até confirmarmos o resultado da instalação. Se ainda não conseguir verificar a versão, entre em contato com o suporte.|Le altre funzioni dell’anello non sono disponibili finché non viene confermato l’esito dell’installazione. Se non riesci a verificare la versione, contatta l’assistenza.|Les autres fonctions de la bague restent indisponibles tant que le résultat de l’installation n’a pas été confirmé. Si vous n’arrivez toujours pas à vérifier la version, contactez le service client.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|We send only your ring’s model name to the manufacturer’s server, not your health records.|Solo enviamos el nombre del modelo del anillo al servidor del fabricante. No enviamos tus registros de salud.|Enviamos apenas o nome do modelo do anel ao servidor do fabricante. Seus registros de saúde não são enviados.|Al server del produttore inviamo solo il nome del modello dell’anello, non i tuoi dati sulla salute.|Seul le nom du modèle de la bague est envoyé au serveur du fabricant. Vos données de santé ne sont pas transmises.
현재 펌웨어|Current firmware|Firmware actual|Firmware atual|Firmware attuale|Micrologiciel actuel
하드웨어 리비전|Hardware revision|Revisión de hardware|Revisão do hardware|Revisione hardware|Révision matérielle
업데이트 가능 여부 확인|Check for updates|Buscar actualizaciones|Verificar atualizações|Verifica aggiornamenti|Rechercher des mises à jour
업데이트 설치|Install update|Instalar actualización|Instalar atualização|Installa aggiornamento|Installer la mise à jour
반지 연결 설정|Ring connection settings|Ajustes de conexión del anillo|Configurações de conexão do anel|Impostazioni di connessione dell’anello|Réglages de connexion de la bague
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|Firmware updates aren’t supported in this setup.|Las actualizaciones de firmware no son compatibles con esta configuración.|Esta configuração não oferece suporte a atualizações de firmware.|Questa configurazione non supporta gli aggiornamenti firmware.|La mise à jour du micrologiciel n’est pas disponible dans cette configuration.
반지를 연결한 뒤 다시 확인해 주세요.|Connect your ring and check again.|Conecta el anillo y vuelve a comprobarlo.|Conecte o anel e verifique novamente.|Collega l’anello e controlla di nuovo.|Connectez votre bague et relancez la vérification.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Wait for the current check to finish.|Espera a que termine la comprobación actual.|Aguarde a conclusão da verificação atual.|Attendi che termini il controllo in corso.|Attendez la fin de la vérification en cours.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|The ring connection changed. Check again.|Ha cambiado la conexión del anillo. Vuelve a comprobarlo.|A conexão do anel mudou. Verifique novamente.|La connessione dell’anello è cambiata. Controlla di nuovo.|La connexion à la bague a changé. Relancez la vérification.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Couldn’t read the firmware version. Check the connection and try again.|No se pudo leer la versión del firmware. Revisa la conexión y vuelve a intentarlo.|Não foi possível ler a versão do firmware. Verifique a conexão e tente novamente.|Impossibile leggere la versione del firmware. Controlla la connessione e riprova.|Impossible de lire la version du micrologiciel. Vérifiez la connexion et réessayez.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|The ring didn’t provide the version details needed to install an update.|El anillo no proporcionó los datos de versión necesarios para instalar una actualización.|O anel não forneceu os dados de versão necessários para instalar uma atualização.|L’anello non ha fornito i dati di versione necessari per installare un aggiornamento.|La bague n’a pas fourni les informations de version nécessaires à l’installation.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|No official update could be verified for this ring.|No se pudo verificar una actualización oficial para este anillo.|Não foi possível verificar uma atualização oficial para este anel.|Non è stato possibile verificare un aggiornamento ufficiale per questo anello.|Aucune mise à jour officielle n’a pu être vérifiée pour cette bague.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Connect your ring to check its firmware.|Conecta el anillo para consultar su firmware.|Conecte o anel para verificar o firmware.|Collega l’anello per controllare il firmware.|Connectez votre bague pour vérifier son micrologiciel.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Check your ring’s firmware version and available updates.|Consulta la versión del firmware y las actualizaciones disponibles.|Consulte a versão do firmware e as atualizações disponíveis.|Controlla la versione del firmware e gli aggiornamenti disponibili.|Consultez la version du micrologiciel et les mises à jour disponibles.
문서를 불러오지 못했습니다.|Couldn’t open the document.|No se pudo abrir el documento.|Não foi possível abrir o documento.|Impossibile aprire il documento.|Impossible d’ouvrir le document.
공식 문서는 한국어로 제공됩니다.|The official document is available in Korean.|El documento oficial está disponible en coreano.|O documento oficial está disponível em coreano.|Il documento ufficiale è disponibile in coreano.|Le document officiel est disponible en coréen.
문의 이메일|Support email|Correo de asistencia|E-mail de suporte|Email di assistenza|Adresse e-mail de l’assistance
이메일 보내기|Send an email|Enviar un correo|Enviar e-mail|Invia un’email|Envoyer un e-mail
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|Email us for help with the app, ring connection, or privacy.|Escríbenos si tienes dudas sobre la app, la conexión del anillo o la privacidad.|Escreva para nós se tiver dúvidas sobre o app, a conexão do anel ou a privacidade.|Scrivici per domande su app, connessione dell’anello o privacy.|Écrivez-nous pour toute question sur l’app, la connexion de la bague ou la confidentialité.
앱에 대한 상세 정보는 준비 중입니다.|More app information is coming soon.|Pronto habrá más información sobre la app.|Em breve, haverá mais informações sobre o app.|A breve saranno disponibili altre informazioni sull’app.|D’autres informations sur l’app seront bientôt disponibles.
버그 신고 양식은 준비 중입니다.|The problem report form is coming soon.|El formulario de incidencias estará disponible próximamente.|O formulário de problemas estará disponível em breve.|Il modulo per le segnalazioni sarà disponibile a breve.|Le formulaire de signalement sera bientôt disponible.
제목|Subject|Asunto|Assunto|Oggetto|Objet
상세 내용|Details|Detalles|Detalhes|Dettagli|Détails
추후 입력 가능|Not available yet|Aún no disponible|Ainda não disponível|Non ancora disponibile|Pas encore disponible
제출 (준비 중)|Submit (coming soon)|Enviar (próximamente)|Enviar (em breve)|Invia (a breve)|Envoyer (bientôt disponible)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|Content coming soon.|Contenido disponible próximamente.|Conteúdo disponível em breve.|Contenuti disponibili a breve.|Contenu bientôt disponible.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Couldn’t load sleep data. Try again.|No se pudieron cargar los datos de sueño. Vuelve a intentarlo.|Não foi possível carregar os dados de sono. Tente novamente.|Impossibile caricare i dati sul sonno. Riprova.|Impossible de charger les données de sommeil. Réessayez.
(충분한 데이터가 모이지 않았습니다.)|(Not enough data yet.)|(Aún no hay datos suficientes.)|(Ainda não há dados suficientes.)|(Non ci sono ancora dati sufficienti.)|(Données encore insuffisantes.)
시작하기|Get started|Empezar|Começar|Inizia|Commencer
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Connect your ring to start tracking your health and praying the Rosary.|Conecta el anillo para empezar a registrar tu salud y rezar el rosario.|Conecte o anel para começar a acompanhar sua saúde e rezar o terço.|Collega l’anello per iniziare a monitorare la salute e recitare il rosario.|Connectez votre bague pour suivre votre santé et prier le chapelet.
설정 탭에서 기기를 연결할 수 있습니다.|You can connect your ring in Settings.|Puedes conectar el anillo en Ajustes.|Você pode conectar o anel nas Configurações.|Puoi collegare l’anello nelle Impostazioni.|Vous pouvez connecter votre bague dans les réglages.
앱으로 이동|Open the app|Abrir la app|Abrir o app|Apri l’app|Ouvrir l’app
묵주와 건강을 함께하는 스마트링|A smart ring for the Rosary and your health.|Un anillo inteligente para rezar el rosario y cuidar tu salud.|Um anel inteligente para rezar o terço e cuidar da sua saúde.|Un anello smart per il rosario e il tuo benessere.|Une bague connectée pour le chapelet et votre santé.
월요일|Monday|Lunes|Segunda-feira|Lunedì|lundi
화요일|Tuesday|Martes|Terça-feira|Martedì|mardi
수요일|Wednesday|Miércoles|Quarta-feira|Mercoledì|mercredi
목요일|Thursday|Jueves|Quinta-feira|Giovedì|jeudi
금요일|Friday|Viernes|Sexta-feira|Venerdì|vendredi
토요일|Saturday|Sábado|Sábado|Sabato|samedi
일요일|Sunday|Domingo|Domingo|Domenica|dimanche
월|Mon|lun|seg|lun|lun.
화|Tue|mar|ter|mar|mar.
수|Wed|mié|qua|mer|mer.
목|Thu|jue|qui|gio|jeu.
금|Fri|vie|sex|ven|ven.
토|Sat|sáb|sáb|sab|sam.
일|Sun|dom|dom|dom|dim.
환희의 신비|Joyful Mysteries|Misterios gozosos|Mistérios gozosos|Misteri gaudiosi|Mystères joyeux
고통의 신비|Sorrowful Mysteries|Misterios dolorosos|Mistérios dolorosos|Misteri dolorosi|Mystères douloureux
영광의 신비|Glorious Mysteries|Misterios gloriosos|Mistérios gloriosos|Misteri gloriosi|Mystères glorieux
빛의 신비|Luminous Mysteries|Misterios luminosos|Mistérios luminosos|Misteri luminosi|Mystères lumineux
기쁨과 감사의 묵상|A reflection on joy and gratitude|Una meditación sobre la alegría y la gratitud|Uma meditação sobre a alegria e a gratidão|Una meditazione sulla gioia e la gratitudine|Méditer la joie et la gratitude
사랑과 헌신의 묵상|A reflection on love and devotion|Una meditación sobre el amor y la entrega|Uma meditação sobre o amor e a entrega|Una meditazione sull’amore e la dedizione|Méditer l’amour et le don de soi
부활과 희망의 묵상|A reflection on resurrection and hope|Una meditación sobre la resurrección y la esperanza|Uma meditação sobre a ressurreição e a esperança|Una meditazione sulla risurrezione e la speranza|Méditer la résurrection et l’espérance
공개와 소명의 묵상|A reflection on Christ’s ministry and vocation|Una meditación sobre el ministerio de Cristo y la vocación|Uma meditação sobre o ministério de Cristo e a vocação|Una meditazione sul ministero di Cristo e la vocazione|Méditer la mission du Christ et notre vocation
천사의 전언|The Annunciation|La Anunciación|A Anunciação|L’Annunciazione|L’Annonciation
엘리사벳 방문|The Visitation|La Visitación|A Visitação|La Visitazione|La Visitation
예수님의 탄생|The Nativity|El nacimiento de Jesús|O nascimento de Jesus|La nascita di Gesù|La Nativité
성전 봉헌|The Presentation in the Temple|La presentación en el Templo|A apresentação no Templo|La presentazione al Tempio|La Présentation de Jésus au Temple
성전에서 찾으신 예수님|The Finding of Jesus in the Temple|Jesús hallado en el Templo|O encontro de Jesus no Templo|Il ritrovamento di Gesù nel Tempio|Le Recouvrement de Jésus au Temple
겟세마니의 기도|The Agony in the Garden|La oración en Getsemaní|A agonia no Horto|L’agonia nel Getsemani|L’Agonie de Jésus à Gethsémani
채찍에 맞으심|The Scourging at the Pillar|La flagelación de Jesús|A flagelação de Jesus|La flagellazione di Gesù|La Flagellation
가시관 쓰심|The Crowning with Thorns|La coronación de espinas|A coroação de espinhos|L’incoronazione di spine|Le Couronnement d’épines
십자가를 지심|The Carrying of the Cross|Jesús con la cruz a cuestas|Jesus carrega a cruz|Gesù porta la croce|Le Portement de croix
십자가상에서 돌아가심|The Crucifixion and Death of Jesus|La crucifixión y muerte de Jesús|A crucificação e morte de Jesus|La crocifissione e morte di Gesù|La Crucifixion et la mort de Jésus
부활|The Resurrection|La Resurrección|A Ressurreição|La Risurrezione|La Résurrection
승천|The Ascension|La Ascensión|A Ascensão|L’Ascensione|L’Ascension
성령 강림|The Descent of the Holy Spirit|La venida del Espíritu Santo|A descida do Espírito Santo|La discesa dello Spirito Santo|La Pentecôte
성모 승천|The Assumption of Mary|La Asunción de María|A Assunção de Maria|L’Assunzione di Maria|L’Assomption de Marie
성모 대관|The Coronation of Mary|La coronación de María|A coroação de Maria|L’incoronazione di Maria|Le Couronnement de Marie
세례|The Baptism of Jesus|El bautismo de Jesús|O batismo de Jesus|Il battesimo di Gesù|Le Baptême de Jésus
가나 혼잔|The Wedding at Cana|Las bodas de Caná|As bodas de Caná|Le nozze di Cana|Les Noces de Cana
가나 혼인 잔치|The Wedding at Cana|Las bodas de Caná|As bodas de Caná|Le nozze di Cana|Les Noces de Cana
하느님 나라 선포|The Proclamation of the Kingdom|El anuncio del Reino de Dios|O anúncio do Reino de Deus|L’annuncio del Regno di Dio|L’Annonce du Royaume
거룩한 변모|The Transfiguration|La Transfiguración|A Transfiguração|La Trasfigurazione|La Transfiguration
마지막 만찬|The Last Supper|La Última Cena|A Última Ceia|L’Ultima Cena|L’Institution de l’Eucharistie
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Reflect on Mary’s humble acceptance of God’s will. Today, may we answer the Lord’s invitation with our own fiat: let it be done.|Medita en la humildad con que María acogió la voluntad de Dios. Respondamos hoy a la invitación del Señor con nuestro propio fiat: hágase.|Medite sobre a humildade com que Maria acolheu a vontade de Deus. Que hoje respondamos ao convite do Senhor também com nosso fiat: faça-se.|Medita sull’umiltà con cui Maria accoglie la volontà di Dio. Rispondiamo oggi all’invito del Signore con il nostro fiat: si faccia.|Méditons sur l’humilité avec laquelle Marie accueille la volonté de Dieu. Aujourd’hui, répondons à l’appel du Seigneur par notre propre « oui ».
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Mary rejoices in God her Savior. May we share that joy with someone by reaching out in love today.|María se alegra en Dios, su Salvador. Compartamos hoy esa alegría acercándonos a alguien con cariño.|Maria se alegra em Deus, seu Salvador. Que hoje partilhemos essa alegria ao procurar alguém com carinho.|Maria gioisce in Dio, suo Salvatore. Condividiamo oggi questa gioia facendoci vicini a qualcuno con amore.|Marie exulte en Dieu, son Sauveur. Partageons cette joie aujourd’hui par un geste d’amour envers quelqu’un.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|The Lord is born in a humble manger. Like the shepherds who received the good news that night, may we bring peace to those we meet today.|El Señor nace en un humilde pesebre. Como los pastores que recibieron la buena noticia aquella noche, llevemos hoy la paz a quienes encontremos.|O Senhor nasce numa humilde manjedoura. Como os pastores que receberam a boa notícia naquela noite, levemos hoje a paz a quem encontrarmos.|Il Signore nasce in un’umile mangiatoia. Come i pastori che quella notte ricevettero la buona notizia, portiamo oggi la pace a chi incontriamo.|Le Seigneur naît dans une humble mangeoire. Comme les bergers qui ont reçu la Bonne Nouvelle cette nuit-là, portons la paix à ceux que nous rencontrerons aujourd’hui.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Simeon and Anna recognized the Lord. May we, too, discover God’s presence in the small moments of everyday life.|Simeón y Ana reconocieron al Señor. Que también nosotros descubramos la presencia de Dios en los pequeños momentos de cada día.|Simeão e Ana reconheceram o Senhor. Que também nós descubramos a presença de Deus nos pequenos momentos do dia a dia.|Simeone e Anna riconobbero il Signore. Anche noi possiamo scoprire la presenza di Dio nei piccoli momenti della vita quotidiana.|Syméon et Anne ont reconnu le Seigneur. Puissions-nous, nous aussi, découvrir la présence de Dieu dans les petits moments du quotidien.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|Jesus turns toward his Father’s work. Let us ask for the grace to live according to God’s will today.|Jesús se ocupa de las cosas de su Padre. Pidamos la gracia de vivir hoy según la voluntad de Dios.|Jesus se ocupa das coisas de seu Pai. Peçamos a graça de viver hoje segundo a vontade de Deus.|Gesù si dedica alle cose del Padre suo. Chiediamo la grazia di vivere oggi secondo la volontà di Dio.|Jésus se consacre aux affaires de son Père. Demandons la grâce de vivre aujourd’hui selon la volonté de Dieu.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|In his sorrow Jesus asks his disciples to stay awake and pray with him. Reflect on how prayer keeps us close to God even when we suffer.|En su tristeza, Jesús pide a sus discípulos que velen y oren con él. Medita en cómo la oración nos mantiene cerca de Dios incluso en el sufrimiento.|Em sua tristeza, Jesus pede aos discípulos que vigiem e rezem com ele. Medite sobre como a oração nos mantém perto de Deus mesmo no sofrimento.|Nella tristezza, Gesù chiede ai discepoli di vegliare e pregare con lui. Medita su come la preghiera ci tenga vicini a Dio anche nella sofferenza.|Dans sa tristesse, Jésus demande à ses disciples de veiller et de prier avec lui. Méditons sur la manière dont la prière nous garde proches de Dieu au cœur de l’épreuve.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Even in suffering, Jesus does not stop loving. Let us offer him the small hardships of this day with love.|Aun en medio del sufrimiento, Jesús no deja de amar. Ofrezcámosle con amor las pequeñas dificultades de hoy.|Mesmo no sofrimento, Jesus não deixa de amar. Ofereçamos a ele, com amor, as pequenas dificuldades de hoje.|Anche nella sofferenza Gesù non smette di amare. Offriamogli con amore le piccole fatiche di oggi.|Même dans la souffrance, Jésus ne cesse d’aimer. Offrons-lui avec amour les petites difficultés de cette journée.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Jesus endures ridicule and pain. May our own wounds heal, and may we learn to meet others without judging them.|Jesús soporta la burla y el dolor. Que sanen nuestras heridas y aprendamos a acoger a los demás sin juzgarlos.|Jesus suporta a zombaria e a dor. Que nossas feridas sejam curadas e que aprendamos a acolher os outros sem julgá-los.|Gesù sopporta lo scherno e il dolore. Possano guarire le nostre ferite e possiamo imparare ad accogliere gli altri senza giudicarli.|Jésus endure les moqueries et la douleur. Puissent nos blessures guérir, et puissions-nous accueillir les autres sans les juger.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Out of love, Jesus carries the weight of our sins. Let us entrust our burdens to him and help carry those of our neighbors.|Por amor, Jesús carga con el peso de nuestros pecados. Confiémosle nuestras cargas y ayudemos a llevar las de los demás.|Por amor, Jesus carrega o peso de nossos pecados. Confiemos a ele nossos fardos e ajudemos a carregar os do próximo.|Per amore Gesù porta il peso dei nostri peccati. Affidiamogli i nostri pesi e aiutiamo il prossimo a portare i suoi.|Par amour, Jésus porte le poids de nos péchés. Confions-lui nos fardeaux et aidons nos proches à porter les leurs.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|On the cross, Jesus’ love is brought to completion. At the end of the day, let us learn to entrust everything to God.|En la cruz se consuma el amor de Jesús. Al terminar el día, aprendamos a confiarlo todo a Dios.|Na cruz, o amor de Jesus chega à plenitude. Ao fim do dia, aprendamos a confiar tudo a Deus.|Sulla croce l’amore di Gesù giunge a compimento. Al termine della giornata, impariamo ad affidare tutto a Dio.|Sur la croix, l’amour de Jésus s’accomplit. En fin de journée, apprenons à tout remettre entre les mains de Dieu.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|The tomb is empty: the Lord has conquered death. May we carry hope beyond despair today.|El sepulcro está vacío: el Señor ha vencido a la muerte. Que hoy conservemos la esperanza incluso en medio de la desesperación.|O túmulo está vazio: o Senhor venceu a morte. Que hoje conservemos a esperança mesmo diante do desânimo.|Il sepolcro è vuoto: il Signore ha vinto la morte. Custodiamo oggi la speranza anche di fronte alla disperazione.|Le tombeau est vide : le Seigneur a vaincu la mort. Portons aujourd’hui l’espérance là où règne le désespoir.
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Jesus promises to remain with us to the end of the age. Let us begin the day remembering that we are not alone.|Jesús promete estar con nosotros hasta el fin de los tiempos. Comencemos el día recordando que no estamos solos.|Jesus promete estar conosco até o fim dos tempos. Comecemos o dia lembrando que não estamos sós.|Gesù promette di essere con noi fino alla fine dei tempi. Iniziamo la giornata ricordando che non siamo soli.|Jésus promet de rester avec nous jusqu’à la fin des temps. Commençons cette journée en nous souvenant que nous ne sommes pas seuls.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|The Holy Spirit comes like fire and gives the disciples courage to bear witness. Let us ask the Spirit for the courage and wisdom we need today.|El Espíritu Santo llega como fuego y da a los discípulos valor para dar testimonio. Pidámosle el valor y la sabiduría que necesitamos hoy.|O Espírito Santo vem como fogo e dá aos discípulos coragem para testemunhar. Peçamos a ele a coragem e a sabedoria de que precisamos hoje.|Lo Spirito Santo viene come fuoco e dà ai discepoli il coraggio di testimoniare. Chiediamogli il coraggio e la sapienza di cui abbiamo bisogno oggi.|L’Esprit Saint descend comme un feu et donne aux disciples le courage de témoigner. Demandons-lui le courage et la sagesse dont nous avons besoin aujourd’hui.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Mary magnifies God with praise and gratitude. Let us make room for a prayer of thanks in the small moments of our day.|María engrandece a Dios con alabanza y gratitud. Hagamos sitio a una oración de gracias en los pequeños momentos del día.|Maria engrandece a Deus com louvor e gratidão. Reservemos um momento para agradecer a Deus nas pequenas coisas do dia.|Maria magnifica Dio con lode e gratitudine. Facciamo spazio a una preghiera di ringraziamento nei piccoli momenti della giornata.|Marie loue Dieu et lui rend grâce. Faisons place à une prière de gratitude dans les petits moments de notre journée.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Mary is the mother of all the faithful. Let us commend our families and neighbors to her intercession today.|María es madre de todos los fieles. Encomendemos hoy a nuestras familias y a nuestros vecinos a su intercesión.|Maria é mãe de todos os fiéis. Confiemos hoje nossas famílias e nossos vizinhos à sua intercessão.|Maria è madre di tutti i fedeli. Affidiamo oggi le nostre famiglie e i nostri vicini alla sua intercessione.|Marie est la mère de tous les croyants. Confions aujourd’hui nos familles et nos proches à son intercession.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|At his baptism, Jesus is revealed as the beloved Son. Reflect on who we are in the light of God’s love.|En su bautismo, Jesús se revela como el Hijo amado. Medita sobre quiénes somos a la luz del amor de Dios.|No batismo, Jesus é revelado como o Filho amado. Medite sobre quem somos à luz do amor de Deus.|Nel battesimo Gesù è rivelato come il Figlio amato. Medita su chi siamo alla luce dell’amore di Dio.|À son baptême, Jésus est révélé comme le Fils bien-aimé. Méditons sur ce que nous sommes à la lumière de l’amour de Dieu.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|At Cana, Jesus responds to those in need. May we notice what those around us need today.|En Caná, Jesús responde a quienes lo necesitan. Estemos hoy atentos a las necesidades de quienes nos rodean.|Em Caná, Jesus atende a quem precisa. Que hoje estejamos atentos às necessidades de quem está ao nosso redor.|A Cana Gesù risponde a chi ha bisogno. Prestiamo oggi attenzione alle necessità di chi ci sta accanto.|À Cana, Jésus répond aux besoins de ceux qui l’entourent. Soyons attentifs aujourd’hui aux besoins de nos proches.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Jesus calls us to repent and believe the Good News. Let us welcome the conversion and hope that make a fresh start possible today.|Jesús nos llama a convertirnos y creer en el Evangelio. Acojamos la conversión y la esperanza que hoy nos permiten empezar de nuevo.|Jesus nos chama à conversão e à fé no Evangelho. Acolhamos a conversão e a esperança que nos permitem recomeçar hoje.|Gesù ci chiama a convertirci e a credere al Vangelo. Accogliamo la conversione e la speranza che oggi ci permettono di ricominciare.|Jésus nous appelle à nous convertir et à croire à la Bonne Nouvelle. Accueillons la conversion et l’espérance qui nous permettent de repartir aujourd’hui.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|The Lord reveals his glory in light. Let us ask for faith so we do not lose sight of that light in dark moments.|El Señor revela su gloria en la luz. Pidamos fe para no perder de vista esa luz en los momentos oscuros.|O Senhor revela sua glória na luz. Peçamos fé para não perder de vista essa luz nos momentos difíceis.|Il Signore rivela la sua gloria nella luce. Chiediamo la fede per non perdere di vista quella luce nei momenti bui.|Le Seigneur révèle sa gloire dans la lumière. Demandons la foi pour garder cette lumière en vue, même dans les moments sombres.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|In the Eucharist, the Lord remains with us in love. May we carry that love into our lives by sharing and serving.|En la Eucaristía, el Señor permanece con nosotros por amor. Llevemos ese amor a nuestra vida compartiendo y sirviendo.|Na Eucaristia, o Senhor permanece conosco por amor. Levemos esse amor à nossa vida, partilhando e servindo.|Nell’Eucaristia il Signore rimane con noi per amore. Portiamo questo amore nella vita, condividendo e servendo.|Dans l’Eucharistie, le Seigneur demeure avec nous par amour. Prolongeons cet amour en partageant et en servant les autres.
''';

final picniqueCatalog = UnmodifiableMapView(<String, List<String>>{
  for (final fields in _catalogRows(
    '$_messages\n$_moreMessages\n$_healthMessages\n$_additionalMessages',
  ))
    fields.first: List.unmodifiable([
      ...fields.skip(1),
      for (final code in additionalLanguageCodes)
        additionalCatalogs[code]![fields.first] ?? fields[1],
    ]),
});

Iterable<List<String>> _catalogRows(String source) sync* {
  for (final line in source.split('\n')) {
    if (line.trim().isEmpty) continue;
    final fields = line
        .split('|')
        .map((part) => part.replaceAll(r'\n', '\n'))
        .toList();
    if (fields.length != 6)
      throw FormatException('Invalid Picnique translation row.');
    yield fields;
  }
}

final _hangul = RegExp(r'[가-힣]');

final _patterns = <(RegExp, List<String>)>[
  (
    RegExp(r'^(.+) 평균은 ([0-9.]+)bpm이에요\.$'),
    [
      '{1}: average {2} bpm',
      '{1}: media de {2} lpm',
      '{1}: média de {2} bpm',
      '{1}: media di {2} bpm',
      '{1} : moyenne de {2} bpm',
    ],
  ),
  (
    RegExp(r'^(.+) 가장 낮았을 때는 ([0-9.]+)bpm이었어요\.$'),
    [
      '{1}: lowest {2} bpm',
      '{1}: mínimo de {2} lpm',
      '{1}: mínimo de {2} bpm',
      '{1}: minimo di {2} bpm',
      '{1} : minimum de {2} bpm',
    ],
  ),
  (
    RegExp(r'^(.+) 가장 높았을 때는 ([0-9.]+)bpm이었어요\.$'),
    [
      '{1}: highest {2} bpm',
      '{1}: máximo de {2} lpm',
      '{1}: máximo de {2} bpm',
      '{1}: massimo di {2} bpm',
      '{1} : maximum de {2} bpm',
    ],
  ),
  (
    RegExp(r'^(.+) (평균|최저|최고) 심박 (데이터|기록)이?가? 아직 없어요\.$'),
    [
      '{1}: no heart rate data yet.',
      '{1}: aún no hay datos de frecuencia cardíaca.',
      '{1}: ainda não há dados de frequência cardíaca.',
      '{1}: non ci sono ancora dati sulla frequenza cardiaca.',
      '{1} : aucune mesure cardiaque pour le moment.',
    ],
  ),
  (
    RegExp(r'^오늘은 목표의 약 (\d+)%를 달성했어요\.$'),
    [
      'You reached about {1}% of your goal today.',
      'Hoy has alcanzado aproximadamente el {1} % de tu objetivo.',
      'Hoje você atingiu cerca de {1}% da meta.',
      'Oggi hai raggiunto circa il {1}% del tuo obiettivo.',
      'Vous avez atteint environ {1} % de votre objectif aujourd’hui.',
    ],
  ),
  (
    RegExp(r'^오늘은 목표 대비 약 (\d+)% 달성했어요! \(130% 이상\)$'),
    [
      'You reached about {1}% of your goal today!',
      '¡Hoy has alcanzado aproximadamente el {1} % de tu objetivo!',
      'Hoje você atingiu cerca de {1}% da meta!',
      'Oggi hai raggiunto circa il {1}% del tuo obiettivo!',
      'Vous avez atteint environ {1} % de votre objectif aujourd’hui !',
    ],
  ),
  (
    RegExp(r'^이메일 앱을 열 수 없습니다\. (\S+) 로 직접 보내 주세요\.$'),
    [
      'Couldn’t open email. Write to {1} directly.',
      'No se pudo abrir el correo. Escribe directamente a {1}.',
      'Não foi possível abrir o e-mail. Escreva diretamente para {1}.',
      'Impossibile aprire l’app di posta. Scrivi direttamente a {1}.',
      'Impossible d’ouvrir la messagerie. Écrivez directement à {1}.',
    ],
  ),
  (RegExp(r'^(\d{1,2})시$'), ['{1}:00', '{1}:00', '{1}:00', '{1}:00', '{1} h']),
  (
    RegExp(r'^목표 (\d+)걸음$'),
    [
      'Goal: {1} steps',
      'Objetivo: {1} pasos',
      'Meta: {1} passos',
      'Obiettivo: {1} passi',
      'Objectif : {1} pas',
    ],
  ),
  (
    RegExp(r'^(?:연결 해제 실패|연결 해제 중 오류가 발생했습니다): .+$'),
    [
      'Couldn’t disconnect the ring.',
      'No se pudo desconectar el anillo.',
      'Não foi possível desconectar o anel.',
      'Impossibile disconnettere l’anello.',
      'Impossible de déconnecter la bague.',
    ],
  ),
  (
    RegExp(r'^데이터 조회 중 오류가 발생했습니다: .+$'),
    [
      'Couldn’t load the data.',
      'No se pudieron cargar los datos.',
      'Não foi possível carregar os dados.',
      'Impossibile caricare i dati.',
      'Impossible de charger les données.',
    ],
  ),
  (
    RegExp(r'^자동 측정 간격: (\d+)분$'),
    [
      'Automatic interval: {1} min',
      'Intervalo automático: {1} min',
      'Intervalo automático: {1} min',
      'Intervallo automatico: {1} min',
      'Intervalle automatique : {1} min',
    ],
  ),
  (
    RegExp(r'^(\d+)분$'),
    ['{1} min', '{1} min', '{1} min', '{1} min', '{1} min'],
  ),
  (
    RegExp(r'^(\d+)분 전$'),
    [
      '{1} min ago',
      'Hace {1} min',
      'Há {1} min',
      '{1} min fa',
      'Il y a {1} min',
    ],
  ),
  (
    RegExp(r'^(\d+)시간 전$'),
    ['{1} h ago', 'Hace {1} h', 'Há {1} h', '{1} h fa', 'Il y a {1} h'],
  ),
  (
    RegExp(r'^(\d+)시간 (\d+)분 전$'),
    [
      '{1} h {2} min ago',
      'Hace {1} h y {2} min',
      'Há {1} h e {2} min',
      '{1} h e {2} min fa',
      'Il y a {1} h {2} min',
    ],
  ),
  (RegExp(r'^1일 전$'), ['Yesterday', 'Ayer', 'Ontem', 'Ieri', 'Hier']),
  (
    RegExp(r'^(\d+)일 전$'),
    [
      '{1} days ago',
      'Hace {1} días',
      'Há {1} dias',
      '{1} giorni fa',
      'Il y a {1} jours',
    ],
  ),
  (
    RegExp(r'^(\d+)시간\s*(\d+)분$'),
    [
      '{1} h {2} min',
      '{1} h {2} min',
      '{1} h {2} min',
      '{1} h {2} min',
      '{1} h {2} min',
    ],
  ),
  (
    RegExp(r'^평균 (\d+)시간 (\d+)분$'),
    [
      'Average: {1} h {2} min',
      'Media: {1} h {2} min',
      'Média: {1} h {2} min',
      'Media: {1} h {2} min',
      'Moyenne : {1} h {2} min',
    ],
  ),
  (
    RegExp(r'^취침 (.+) · 기상 (.+)$'),
    [
      'Bedtime {1} · Wake-up {2}',
      'Al acostarse {1} · Al despertar {2}',
      'Ao dormir {1} · Ao acordar {2}',
      'A letto {1} · Risveglio {2}',
      'Coucher à {1} · Réveil à {2}',
    ],
  ),
  (
    RegExp(r'^충전 중 (\d+%)$'),
    [
      'Charging · {1}',
      'Cargando · {1}',
      'Carregando · {1}',
      'In carica · {1}',
      'En charge · {1}',
    ],
  ),
  (
    RegExp(r'^(.+) \(재연결 중…\)$'),
    [
      'Reconnecting to {1}…',
      'Volviendo a conectar {1}…',
      'Reconectando {1}…',
      'Riconnessione a {1}…',
      'Reconnexion à {1}…',
    ],
  ),
  (
    RegExp(r'^연결되었습니다: (.+)$'),
    [
      'Connected to {1}',
      'Conectado a {1}',
      'Conectado a {1}',
      'Collegato a {1}',
      'Connecté à {1}',
    ],
  ),
  (
    RegExp(r'^(.+)\n잠시만 기다려 주세요$'),
    [
      '{1}\nPlease wait a moment.',
      '{1}\nEspera un momento.',
      '{1}\nAguarde um momento.',
      '{1}\nAttendi un momento.',
      '{1}\nPatientez un instant.',
    ],
  ),
  (
    RegExp(r'^심박수 (.+ bpm.*)$'),
    [
      'Heart rate: {1}',
      'Frecuencia cardíaca: {1}',
      'Frequência cardíaca: {1}',
      'Frequenza cardiaca: {1}',
      'Fréquence cardiaque : {1}',
    ],
  ),
  (
    RegExp(r'^혈중산소 (.+%)$'),
    [
      'Blood oxygen: {1}',
      'Oxígeno en sangre: {1}',
      'Oxigênio no sangue: {1}',
      'Ossigeno nel sangue: {1}',
      'Saturation en oxygène : {1}',
    ],
  ),
  (
    RegExp(r'^링 추정 스트레스 점수: (\d+(?:\.\d+)?)점$'),
    [
      'Ring-estimated stress score: {1} pts',
      'Puntuación de estrés estimada por el anillo: {1} pts.',
      'Pontuação de estresse estimada pelo anel: {1} pts.',
      'Punteggio di stress stimato dall’anello: {1} pt',
      'Score de stress estimé par la bague : {1} pts',
    ],
  ),
  (
    RegExp(r'^버전 (.+) \((.+)\)$'),
    [
      'Version {1} ({2})',
      'Versión {1} ({2})',
      'Versão {1} ({2})',
      'Versione {1} ({2})',
      'Version {1} ({2})',
    ],
  ),
  (
    RegExp(r'^1\s*단$'),
    ['1 decade', '1 decena', '1 dezena', '1 decina', '1 dizaine'],
  ),
  (
    RegExp(r'^(\d+)\s*단$'),
    ['{1} decades', '{1} decenas', '{1} dezenas', '{1} decine', '{1} dizaines'],
  ),
  (
    RegExp(r'^기록하신 (\d+)단을\n2027 서울 세계청년대회\(WYD\)에 봉헌하시겠습니까\?$'),
    [
      'Offer your {1} for World Youth Day Seoul 2027?',
      '¿Quieres ofrecer tus {1} por la Jornada Mundial de la Juventud Seúl 2027?',
      'Quer oferecer suas {1} pela Jornada Mundial da Juventude Seul 2027?',
      'Vuoi offrire le tue {1} per la Giornata Mondiale della Gioventù di Seul 2027?',
      'Souhaitez-vous offrir {1} pour les JMJ de Séoul 2027 ?',
    ],
  ),
  (
    RegExp(r'^(\d+)단이 WYD에 봉헌되었습니다\.\n감사합니다\.$'),
    [
      'Your offering of {1} was sent. Thank you.',
      'Se ha enviado tu ofrenda de {1}. Gracias.',
      'Sua oferta de {1} foi enviada. Agradecemos.',
      'La tua offerta di {1} è stata inviata. Grazie.',
      'Votre offrande de {1} a été envoyée. Merci.',
    ],
  ),
  (
    RegExp(r'^(.+) 다섯 묵상$'),
    [
      'Five reflections: {1}',
      'Cinco meditaciones: {1}',
      'Cinco meditações: {1}',
      'Cinque meditazioni: {1}',
      'Cinq méditations : {1}',
    ],
  ),
  (
    RegExp(r'^오늘은 (\d+)번째 묵상에 집중해 보세요\.$'),
    [
      'Focus on reflection {1} today.',
      'Hoy, céntrate en la meditación {1}.',
      'Hoje, concentre-se na meditação {1}.',
      'Oggi soffermati sulla meditazione {1}.',
      'Aujourd’hui, concentrez-vous sur la méditation nº {1}.',
    ],
  ),
];

String? translatePicniquePattern(String source, int language) {
  if (!_hangul.hasMatch(source)) return null;
  final stateError = 'Bad state: ';
  if (source.startsWith(stateError)) {
    final translated = picniqueCatalog[source.substring(stateError.length)];
    if (translated != null) return translated[language];
  }
  final scripture = RegExp(
    r'^(루카|마태|요한|사도|마르코) (\d+), (.+)$',
  ).firstMatch(source);
  if (scripture != null) {
    final name = const {
      '루카': [
        'Luke',
        'Lucas',
        'Lucas',
        'Luca',
        'Luc',
        'Lucas',
        'Łk',
        'Lk',
        'Luka',
        'Lc',
      ],
      '마태': [
        'Matthew',
        'Mateo',
        'Mateus',
        'Matteo',
        'Matthieu',
        'Mateo',
        'Mt',
        'Mt',
        'Mathayo',
        'Mt',
      ],
      '요한': [
        'John',
        'Juan',
        'João',
        'Giovanni',
        'Jean',
        'Juan',
        'J',
        'Joh',
        'Yohane',
        'Ga',
      ],
      '사도': [
        'Acts',
        'Hechos',
        'Atos',
        'Atti',
        'Actes',
        'Mga Gawa',
        'Dz',
        'Apg',
        'Matendo ya Mitume',
        'Cv',
      ],
      '마르코': [
        'Mark',
        'Marcos',
        'Marcos',
        'Marco',
        'Marc',
        'Marcos',
        'Mk',
        'Mk',
        'Marko',
        'Mc',
      ],
    }[scripture[1]]![language];
    final separator = language == 0 ? ':' : ', ';
    return '$name ${scripture[2]}$separator${scripture[3]}';
  }
  for (final (regex, variants) in _patterns) {
    final match = regex.firstMatch(source);
    if (match == null) continue;
    var translated = language < variants.length
        ? variants[language]
        : (additionalPatterns[picniqueTranslationCodes[language]]![variants
                  .first] ??
              variants.first);
    for (var i = 1; i <= match.groupCount; i++) {
      var part = match[i]!;
      if (source.contains('봉헌') && i == 1 && int.tryParse(part) != null) {
        part = translatePicniquePattern('$part 단', language) ?? part;
      } else {
        part = picniqueCatalog[part]?[language] ?? part;
      }
      translated = translated.replaceAll('{$i}', part);
    }
    return translated;
  }
  return null;
}

const _healthMessages = r'''
평균 심박수|Average heart rate|Frecuencia cardíaca media|Frequência cardíaca média|Frequenza cardiaca media|Fréquence cardiaque moyenne
수면 중 심박수|Sleeping heart rate|Frecuencia cardíaca durante el sueño|Frequência cardíaca durante o sono|Frequenza cardiaca durante il sonno|Fréquence cardiaque pendant le sommeil
안정 시 심박수|Resting heart rate|Frecuencia cardíaca en reposo|Frequência cardíaca em repouso|Frequenza cardiaca a riposo|Fréquence cardiaque au repos
평균 걸음수|Average steps|Media de pasos|Média de passos|Media dei passi|Nombre moyen de pas
목표 대비|Progress toward your goal|Progreso hacia tu objetivo|Progresso rumo à meta|Progresso verso l’obiettivo|Progression vers votre objectif
하루 간|Daily average|Media diaria|Média diária|Media giornaliera|Moyenne quotidienne
변동폭|Variability|Variabilidad|Variabilidade|Variabilità|Variabilité
총 수면 시간|Total sleep time|Tiempo total de sueño|Tempo total de sono|Durata totale del sonno|Durée totale de sommeil
깸 횟수|Awakenings|Despertares|Despertares|Risvegli|Réveils
취침 규칙성|Bedtime consistency|Regularidad al acostarte|Regularidade do horário de dormir|Regolarità dell’orario in cui vai a letto|Régularité de l’heure du coucher
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|More data is needed to show heart rate trends.|Se necesitan más datos para mostrar las tendencias de frecuencia cardíaca.|São necessários mais dados para mostrar tendências de frequência cardíaca.|Servono più dati per mostrare le tendenze della frequenza cardiaca.|Il faut davantage de données pour afficher les tendances cardiaques.
산소포화도가 미세하게 떨어진 상태예요.|Your blood oxygen readings are slightly lower than usual.|Tus lecturas de oxígeno en sangre son un poco más bajas de lo habitual.|As leituras de oxigênio no sangue estão um pouco abaixo do habitual.|I valori di ossigeno nel sangue sono leggermente più bassi del solito.|Vos mesures de saturation en oxygène sont légèrement plus basses que d’habitude.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Consider checking your readings during sleep.|Puedes revisar las lecturas durante el sueño.|Vale conferir as leituras durante o sono.|Puoi controllare le misurazioni durante il sonno.|Vous pouvez consulter vos mesures pendant le sommeil.
호흡과 산소 공급이 건강한 범위예요.|Your blood oxygen readings are within your usual range.|Tus lecturas de oxígeno en sangre están dentro de tu rango habitual.|As leituras de oxigênio no sangue estão na sua faixa habitual.|I valori di ossigeno nel sangue rientrano nel tuo intervallo abituale.|Vos mesures de saturation en oxygène se situent dans votre plage habituelle.
지금의 생활 패턴을 잘 유지해보세요.|Keep up your usual routine.|Mantén tu rutina habitual.|Mantenha sua rotina habitual.|Mantieni le tue abitudini.|Gardez vos habitudes.
산소포화도 변동폭이 큰 편입니다.|Your blood oxygen readings varied more than usual.|Tus lecturas de oxígeno en sangre variaron más de lo habitual.|As leituras de oxigênio no sangue variaram mais do que de costume.|I valori di ossigeno nel sangue sono variati più del solito.|Vos mesures de saturation en oxygène ont davantage varié que d’habitude.
안정이 필요할 수 있어요.|You may benefit from a short rest.|Un breve descanso puede venirte bien.|Uma breve pausa pode ajudar.|Una breve pausa potrebbe aiutarti.|Une courte pause pourrait vous faire du bien.
호흡 리듬이 안정적으로 유지되고 있습니다.|Your readings have been steady.|Tus lecturas se han mantenido estables.|As leituras se mantiveram estáveis.|Le misurazioni si sono mantenute stabili.|Vos mesures sont restées stables.
호흡 리듬이 대체로 안정적입니다.|Your readings have been mostly steady.|En general, tus lecturas se han mantenido estables.|De modo geral, as leituras se mantiveram estáveis.|Le misurazioni sono state perlopiù stabili.|Vos mesures sont restées globalement stables.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Your heart rate readings have been slightly higher than usual.|Tus lecturas de frecuencia cardíaca han sido algo más altas de lo habitual.|As leituras de frequência cardíaca ficaram um pouco acima do habitual.|I valori della frequenza cardiaca sono stati un po’ più alti del solito.|Votre fréquence cardiaque a été légèrement plus élevée que d’habitude.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|If you feel tired, consider taking it easy today.|Si sientes cansancio, tómate el día con calma.|Se sentir cansaço, pegue leve hoje.|Se ti senti stanco, prenditela con calma oggi.|Si vous vous sentez fatigué, levez un peu le pied aujourd’hui.
평균 심박수가 무난하게 유지되고 있어요.|Your average heart rate has been steady.|Tu frecuencia cardíaca media se ha mantenido estable.|Sua frequência cardíaca média se manteve estável.|La tua frequenza cardiaca media si è mantenuta stabile.|Votre fréquence cardiaque moyenne est restée stable.
지금 페이스 그대로 가도 좋아요.|Keep up your usual pace.|Sigue a tu ritmo habitual.|Mantenha seu ritmo habitual.|Mantieni il tuo ritmo abituale.|Gardez votre rythme habituel.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Your resting heart rate is a little higher than usual.|Tu frecuencia cardíaca en reposo está un poco más alta de lo habitual.|Sua frequência cardíaca em repouso está um pouco acima do habitual.|La frequenza cardiaca a riposo è un po’ più alta del solito.|Votre fréquence cardiaque au repos est un peu plus élevée que d’habitude.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Take a moment to breathe and rest.|Tómate un momento para respirar y descansar.|Reserve um momento para respirar e descansar.|Prenditi un momento per respirare e riposare.|Prenez un moment pour respirer et vous reposer.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Your resting heart rate is close to its usual level.|Tu frecuencia cardíaca en reposo está cerca de su nivel habitual.|Sua frequência cardíaca em repouso está perto do nível habitual.|La frequenza cardiaca a riposo è vicina al livello abituale.|Votre fréquence cardiaque au repos est proche de votre niveau habituel.
몸이 차분한 상태예요.|Your readings are steady.|Tus lecturas se mantienen estables.|As leituras estão estáveis.|Le misurazioni sono stabili.|Vos mesures sont stables.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Last night’s heart rate pattern was a little different from usual.|Anoche, tu frecuencia cardíaca durante el sueño fue algo distinta de lo habitual.|Na última noite, o padrão da frequência cardíaca durante o sono foi um pouco diferente do habitual.|La scorsa notte l’andamento della frequenza cardiaca nel sonno era un po’ diverso dal solito.|Votre rythme cardiaque de la nuit dernière différait légèrement de votre rythme habituel.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Take it easy today and pay attention to how you feel.|Tómate el día con calma y presta atención a cómo te sientes.|Pegue leve hoje e observe como você se sente.|Oggi evita di strafare e ascolta come ti senti.|Ménagez-vous aujourd’hui et restez à l’écoute de vos sensations.
자는 동안 심박수가 잘 내려갔어요.|Your heart rate settled while you slept.|Tu frecuencia cardíaca bajó mientras dormías.|Sua frequência cardíaca diminuiu durante o sono.|La frequenza cardiaca è scesa durante il sonno.|Votre fréquence cardiaque a diminué pendant votre sommeil.
몸이 충분히 쉬었다는 신호예요.|That can be a sign of rest.|Puede ser una señal de descanso.|Isso pode ser um sinal de descanso.|Può essere un segno di riposo.|Cela peut correspondre à une période de repos.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|You moved at least 30% less than usual today.|Hoy te has movido al menos un 30 % menos de lo habitual.|Hoje você se movimentou pelo menos 30% menos do que de costume.|Oggi ti sei mosso almeno il 30% in meno del solito.|Vous avez bougé au moins 30 % de moins que d’habitude aujourd’hui.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|You moved 10–30% less than usual today.|Hoy te has movido entre un 10 % y un 30 % menos de lo habitual.|Hoje você se movimentou de 10% a 30% menos do que de costume.|Oggi ti sei mosso dal 10% al 30% in meno del solito.|Vous avez bougé de 10 à 30 % de moins que d’habitude aujourd’hui.
평소와 비슷한 활동량이에요. (±10% 이내)|Your activity is close to usual (within 10%).|Tu actividad es similar a la habitual (diferencia de hasta un 10 %).|Sua atividade está próxima do habitual (diferença de até 10%).|La tua attività è simile al solito (differenza entro il 10%).|Votre activité est proche de votre niveau habituel (à 10 % près).
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|You moved at least 10% more than usual today.|Hoy te has movido al menos un 10 % más de lo habitual.|Hoje você se movimentou pelo menos 10% a mais do que de costume.|Oggi ti sei mosso almeno il 10% in più del solito.|Vous avez bougé au moins 10 % de plus que d’habitude aujourd’hui.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|You reached less than 60% of your activity goal today.|Hoy has alcanzado menos del 60 % de tu objetivo de actividad.|Hoje você atingiu menos de 60% da sua meta de atividade.|Oggi hai raggiunto meno del 60% dell’obiettivo di attività.|Vous avez atteint moins de 60 % de votre objectif d’activité aujourd’hui.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|You reached today’s activity goal. Well done!|Has alcanzado tu objetivo de actividad de hoy. ¡Bien hecho!|Você atingiu a meta de atividade de hoje. Parabéns!|Hai raggiunto l’obiettivo di attività di oggi. Ottimo lavoro!|Vous avez atteint votre objectif d’activité aujourd’hui. Bravo !
평소보다 수면시간이 줄었어요.|You slept less than usual.|Has dormido menos de lo habitual.|Você dormiu menos do que de costume.|Hai dormito meno del solito.|Vous avez dormi moins longtemps que d’habitude.
컨디션에 영향을 줄 수 있습니다.|You may feel the difference today.|Puede que hoy notes la diferencia.|Você pode sentir a diferença hoje.|Oggi potresti notare la differenza.|Vous pourriez en ressentir les effets aujourd’hui.
총수면시간이 충분해요.|You got plenty of sleep.|Has dormido bastante.|Você dormiu bastante.|Hai dormito a sufficienza.|Vous avez dormi longtemps.
오늘 컨디션이 좋을 가능성이 높아요.|You may feel more rested today.|Puede que hoy te sientas con más descanso.|Você pode se sentir com mais disposição hoje.|Oggi potresti sentirti più riposato.|Vous pourriez vous sentir plus reposé aujourd’hui.
총수면시간이 평소와 비슷해요.|You slept about as long as usual.|Has dormido más o menos lo mismo que de costumbre.|Você dormiu aproximadamente o mesmo tempo de costume.|Hai dormito più o meno quanto al solito.|Vous avez dormi à peu près aussi longtemps que d’habitude.
밤에 깨는 횟수가 늘었어요.|You woke up more often than usual.|Te has despertado más veces de lo habitual.|Você acordou mais vezes do que de costume.|Ti sei svegliato più spesso del solito.|Vous vous êtes réveillé plus souvent que d’habitude.
수면 안정성이 떨어진 신호입니다.|Your sleep may have been more interrupted.|Puede que tu sueño haya sido más interrumpido.|Seu sono pode ter sido mais interrompido.|Il tuo sonno potrebbe essere stato più interrotto.|Votre sommeil a peut-être été plus souvent interrompu.
평소보다 뒤척임이 조금 많았어요.|Your sleep was a little more restless than usual.|Tu sueño ha sido un poco más inquieto de lo habitual.|Seu sono foi um pouco mais agitado do que de costume.|Il tuo sonno è stato un po’ più agitato del solito.|Votre sommeil a été un peu plus agité que d’habitude.
밤 동안 거의 깨지 않으셨어요.|You rarely woke up during the night.|Apenas te has despertado durante la noche.|Você quase não acordou durante a noite.|Ti sei svegliato di rado durante la notte.|Vous vous êtes rarement réveillé pendant la nuit.
깊고 안정적인 수면이었어요.|Your sleep was deep and steady.|Tu sueño ha sido profundo y estable.|Seu sono foi profundo e estável.|Il tuo sonno è stato profondo e regolare.|Votre sommeil a été profond et régulier.
취침 시간이 불규칙해지고 있어요.|Your bedtime is becoming less regular.|Tu hora de acostarte es cada vez menos regular.|Seu horário de dormir está ficando menos regular.|L’orario in cui vai a letto sta diventando meno regolare.|Votre heure de coucher devient moins régulière.
취침 패턴이 잘 유지되고 있어요.|Your bedtime is staying consistent.|Mantienes un horario regular para acostarte.|Seu horário de dormir continua regular.|Mantieni un orario regolare per andare a letto.|Votre heure de coucher reste régulière.
야간 HRV|Nighttime HRV|VFC nocturna|VFC noturna|HRV notturna|Variabilité de la fréquence cardiaque pendant la nuit
메시지를 불러오고 있어요...|Loading insights…|Cargando tendencias…|Carregando tendências…|Caricamento delle tendenze…|Chargement des tendances…
메시지를 불러오지 못했어요.|Couldn’t load your insights.|No se pudieron cargar las tendencias.|Não foi possível carregar as tendências.|Impossibile caricare le tendenze.|Impossible de charger les tendances.
잠시 후 다시 확인해 주세요.|Check again in a moment.|Vuelve a comprobarlo en un momento.|Verifique novamente em instantes.|Controlla di nuovo tra poco.|Réessayez dans un instant.
조금 더 모이면 알려드릴게요.|We’ll show more once there’s enough data.|Te mostraremos más cuando haya datos suficientes.|Mostraremos mais quando houver dados suficientes.|Mostreremo di più quando ci saranno dati sufficienti.|D’autres informations s’afficheront quand il y aura assez de données.
''';

const _additionalMessages = r'''
(알 수 없음)|(Unknown)|(Desconocido)|(Desconhecido)|(Sconosciuto)|(Inconnu)
홈|Home|Inicio|Início|Home|Accueil
요약|Overview|Resumen|Resumo|Riepilogo|Vue d’ensemble
건강 상태|Health status|Estado de salud|Estado de saúde|Stato di salute|État de santé
상태|Status|Estado|Status|Stato|État
알림|Alerts|Avisos|Alertas|Avvisi|Alertes
알림이 없습니다.|No alerts.|No hay avisos.|Não há alertas.|Nessun avviso.|Aucune alerte.
미확인 알림|Unread alerts|Avisos sin leer|Alertas não lidos|Avvisi non letti|Alertes non lues
건|items|elementos|itens|elementi|éléments
기관 연결|Care connections|Conexiones de cuidado|Rede de cuidado|Contatti di assistenza|Contacts d’accompagnement
보호자/기관 연결|Caregivers and services|Cuidadores y servicios|Cuidadores e serviços|Assistenti e servizi|Aidants et services
담당 생활지원사와 보호자 연결 정보를 표시합니다.|See contact details for your care worker and caregiver.|Consulta los datos de contacto de tu asistente y cuidador.|Veja os contatos do seu assistente e cuidador.|Consulta i contatti dell’operatore di assistenza e di chi si prende cura di te.|Consultez les coordonnées de votre intervenant et de votre aidant.
기기 상태|Device status|Estado del dispositivo|Status do dispositivo|Stato del dispositivo|État de l’appareil
반지 상태|Ring status|Estado del anillo|Status do anel|Stato dell’anello|État de la bague
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Check the battery, connection, and firmware version.|Consulta la batería, la conexión y la versión del firmware.|Confira a bateria, a conexão e a versão do firmware.|Controlla batteria, connessione e versione del firmware.|Vérifiez la batterie, la connexion et la version du micrologiciel.
컨디션 점검|Check how you feel|Revisa cómo te sientes|Confira como você está|Controlla come ti senti|Notez comment vous vous sentez
재연결 중|Reconnecting|Reconectando|Reconectando|Riconnessione|Reconnexion en cours
연결 확인|Check connection|Revisar la conexión|Verificar a conexão|Controlla la connessione|Vérifier la connexion
트렌드|Trends|Tendencias|Tendências|Andamenti|Tendances
긴급 연락|Emergency contacts|Contactos de emergencia|Contatos de emergência|Contatti di emergenza|Contacts d’urgence
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|As you pray the Rosary, tap to count and take a moment to reflect on today’s mystery.|Mientras rezas el rosario, toca para contar y dedica un momento a meditar en el misterio de hoy.|Enquanto reza o terço, toque para contar e reserve um momento para meditar sobre o mistério de hoje.|Mentre reciti il rosario, tocca per contare e prenditi un momento per meditare sul mistero di oggi.|Pendant le chapelet, touchez la bague pour compter les dizaines et méditez un instant sur le mystère du jour.
오늘의 심박 메시지|Today’s heart rate insights|Resumen de frecuencia cardíaca de hoy|Tendências de frequência cardíaca de hoje|Riepilogo della frequenza cardiaca di oggi|Votre rythme cardiaque aujourd’hui
오늘의 건강 메세지|Today’s health insights|Resumen de salud de hoy|Resumo de saúde de hoje|Riepilogo della salute di oggi|Vos données de santé aujourd’hui
평균 총 수면시간|Average total sleep|Tiempo medio de sueño total|Tempo médio de sono total|Durata media del sonno totale|Durée moyenne du sommeil
평균 깸 시간|Average awake time|Tiempo medio despierto|Tempo médio acordado|Tempo medio di veglia|Durée moyenne d’éveil
평균 얕은수면시간|Average light sleep|Tiempo medio de sueño ligero|Tempo médio de sono leve|Durata media del sonno leggero|Durée moyenne du sommeil léger
평균 렘수면 시간|Average REM sleep|Tiempo medio de sueño REM|Tempo médio de sono REM|Durata media del sonno REM|Durée moyenne du sommeil paradoxal
평균 깊은수면시간|Average deep sleep|Tiempo medio de sueño profundo|Tempo médio de sono profundo|Durata media del sonno profondo|Durée moyenne du sommeil profond
유효한 측정값을 받지 못했습니다.|No valid reading was received.|No se recibió una lectura válida.|Nenhuma leitura válida foi recebida.|Non è stata ricevuta una misurazione valida.|Aucune mesure valide reçue.
지원하지 않는 측정입니다.|This measurement isn’t supported.|Esta medición no es compatible.|Esta medição não é compatível.|Questa misurazione non è supportata.|Cette mesure n’est pas prise en charge.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|There’s no recovery data from last night yet. Check again after you’ve slept.|Aún no hay datos de recuperación de anoche. Vuelve a consultar después de dormir.|Ainda não há dados de recuperação da última noite. Confira novamente depois de dormir.|Non ci sono ancora dati di recupero della scorsa notte. Controlla di nuovo dopo aver dormito.|Aucune donnée de récupération pour la nuit dernière. Consultez à nouveau après avoir dormi.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|There’s not enough HRV data to compare with your two-week average.|Aún no hay datos suficientes de VFC para compararlos con tu media de dos semanas.|Ainda não há dados suficientes de VFC para comparar com sua média de duas semanas.|Non ci sono ancora dati HRV sufficienti per un confronto con la media di due settimane.|Les données de variabilité cardiaque sont insuffisantes pour une comparaison sur deux semaines.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Your recovery indicator is slightly below its two-week average.|Tu indicador de recuperación está un poco por debajo de la media de dos semanas.|Seu indicador de recuperação está um pouco abaixo da média de duas semanas.|L’indicatore di recupero è un po’ sotto la media di due settimane.|Votre indicateur de récupération est légèrement inférieur à sa moyenne sur deux semaines.
잠깐 쉬어가도 괜찮아요.|Consider taking a short break.|Puedes tomarte un breve descanso.|Você pode fazer uma breve pausa.|Puoi concederti una breve pausa.|Vous pouvez faire une courte pause.
스트레스 반응이 무난하게 조절되고 있어요.|Your stress trend is staying steady.|Tu tendencia de estrés se mantiene estable.|Sua tendência de estresse se mantém estável.|L’andamento dello stress si mantiene stabile.|Votre tendance de stress reste stable.
지금 리듬 그대로 가도 좋아요.|Keep up your usual rhythm.|Sigue a tu ritmo habitual.|Mantenha seu ritmo habitual.|Mantieni il tuo ritmo abituale.|Gardez votre rythme habituel.
휴식이 잘 받아들여지고 있어요.|Your rest appears to be helping.|Parece que el descanso te está ayudando.|O descanso parece estar ajudando.|Il riposo sembra aiutarti.|Le repos semble vous faire du bien.
회복력이 올라가는 중이에요.|Your recovery indicator is rising.|Tu indicador de recuperación está subiendo.|Seu indicador de recuperação está subindo.|Il tuo indicatore di recupero è in aumento.|Votre indicateur de récupération augmente.
어젯밤 회복이 평소보다 낮았어요.|Last night’s recovery indicator was lower than usual.|Anoche, tu indicador de recuperación fue más bajo de lo habitual.|Na última noite, seu indicador de recuperação ficou abaixo do habitual.|La scorsa notte l’indicatore di recupero era più basso del solito.|L’indicateur de récupération de la nuit dernière était plus bas que d’habitude.
오늘은 가볍게 움직이는 게 좋아요.|Consider keeping activity light today.|Hoy puede ser mejor hacer actividad suave.|Considere fazer atividades leves hoje.|Oggi puoi scegliere un’attività leggera.|Vous pouvez privilégier une activité légère aujourd’hui.
회복 지표가 며칠째 내려가고 있어요.|Your recovery indicator has fallen for several days.|Tu indicador de recuperación lleva varios días bajando.|Seu indicador de recuperação caiu por vários dias.|L’indicatore di recupero è in calo da alcuni giorni.|Votre indicateur de récupération est en baisse depuis plusieurs jours.
수면·휴식 패턴을 한번 점검해볼까요?|Consider reviewing your sleep and rest habits.|Puedes revisar tus hábitos de sueño y descanso.|Vale revisar seus hábitos de sono e descanso.|Puoi rivedere le tue abitudini di sonno e riposo.|Vous pouvez revoir vos habitudes de sommeil et de repos.
어제보다 회복 지표가 조금 낮아졌어요.|Your recovery indicator is a little lower than yesterday.|Tu indicador de recuperación es algo más bajo que ayer.|Seu indicador de recuperação está um pouco abaixo de ontem.|L’indicatore di recupero è un po’ più basso di ieri.|Votre indicateur de récupération est un peu plus bas qu’hier.
오늘은 무리하지 않는 게 좋겠어요.|Consider taking it easy today.|Hoy puede ser mejor tomártelo con calma.|Considere pegar leve hoje.|Oggi puoi prendertela con calma.|Vous pouvez lever le pied aujourd’hui.
회복 신호가 좋아 보여요.|Your recovery indicator looks better.|Tu indicador de recuperación parece haber mejorado.|Seu indicador de recuperação parece ter melhorado.|L’indicatore di recupero sembra migliorato.|Votre indicateur de récupération s’est amélioré.
오늘 컨디션을 기대해도 괜찮아요.|You may feel more rested today.|Puede que hoy te sientas con más descanso.|Você pode se sentir com mais disposição hoje.|Oggi potresti sentirti più riposato.|Vous pourriez vous sentir plus reposé aujourd’hui.
어젯밤 회복이 평소랑 비슷해요.|Last night’s recovery indicator was close to usual.|Anoche, tu indicador de recuperación fue similar al habitual.|Na última noite, seu indicador de recuperação ficou perto do habitual.|La scorsa notte l’indicatore di recupero era vicino al valore abituale.|L’indicateur de récupération de la nuit dernière était proche de votre niveau habituel.
지금 생활 패턴을 유지해보세요.|Keep up your usual routine.|Mantén tu rutina habitual.|Mantenha sua rotina habitual.|Mantieni le tue abitudini.|Gardez vos habitudes.
이번 주|This week|Esta semana|Esta semana|Questa settimana|Cette semaine
이번 달|This month|Este mes|Este mês|Questo mese|Ce mois-ci
최근 3개월|Last three months|Últimos tres meses|Últimos três meses|Ultimi tre mesi|Trois derniers mois
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|It was lower than usual, which may reflect rest.|Fue más baja de lo habitual, lo que puede reflejar descanso.|Ficou abaixo do habitual, o que pode refletir descanso.|Era più bassa del solito, un possibile segno di riposo.|La valeur était plus basse que d’habitude, ce qui peut correspondre à du repos.
무난하게 유지되고 있어요.|The readings stayed steady.|Las lecturas se mantuvieron estables.|As leituras se mantiveram estáveis.|Le misurazioni si sono mantenute stabili.|Les mesures sont restées stables.
조금 활발한 편이에요. 충분히 쉬어주세요.|This was slightly higher. Make time to rest.|Fue un poco más alta. Reserva tiempo para descansar.|Ficou um pouco mais alta. Reserve um tempo para descansar.|Era un po’ più alta. Concediti del tempo per riposare.|La valeur était légèrement plus élevée. Prenez le temps de vous reposer.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|It was higher than usual. Consider taking it easy today.|Fue más alta de lo habitual. Puedes tomarte el día con calma.|Ficou acima do habitual. Considere pegar leve hoje.|Era più alta del solito. Oggi puoi prendertela con calma.|La valeur était plus élevée que d’habitude. Vous pouvez lever le pied aujourd’hui.
휴식이 잘 된 순간이에요.|This may reflect a period of rest.|Puede reflejar un periodo de descanso.|Isso pode refletir um período de descanso.|Può riflettere un periodo di riposo.|Cela peut correspondre à une période de repos.
몸이 차분해진 구간이 있었어요.|There was a period of lower readings.|Hubo un periodo con lecturas más bajas.|Houve um período com leituras mais baixas.|C’è stato un periodo con valori più bassi.|Les mesures ont été plus basses pendant un moment.
활동이나 긴장이 있었을 수 있어요.|Activity or tension may have played a role.|Es posible que influyeran la actividad o la tensión.|Atividade ou tensão podem ter influenciado.|L’attività o la tensione potrebbero aver influito.|L’activité ou la tension a pu jouer un rôle.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|This can occur with light exercise or stress.|Esto puede ocurrir con ejercicio suave o estrés.|Isso pode ocorrer com exercício leve ou estresse.|Può succedere con attività leggera o stress.|Cela peut se produire lors d’un effort léger ou en cas de stress.
크게 벗어나지 않은 범위예요.|The reading was close to the usual range.|La lectura estuvo cerca del rango habitual.|A leitura ficou perto da faixa habitual.|La misurazione era vicina all’intervallo abituale.|La mesure était proche de la plage habituelle.
조금만 더 움직여볼까요?|A little more movement can bring you closer to your goal.|Un poco más de movimiento puede acercarte a tu objetivo.|Um pouco mais de movimento pode aproximar você da meta.|Un po’ di movimento in più può avvicinarti all’obiettivo.|Un peu plus de mouvement peut vous rapprocher de votre objectif.
아주 활발하게 움직인 하루였어요.|You had a very active day.|Ha sido un día muy activo.|Seu dia foi bastante ativo.|È stata una giornata molto attiva.|Vous avez eu une journée très active.
''';

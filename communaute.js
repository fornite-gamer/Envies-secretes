/* Envies secrètes — Communauté : carte par zones, stories/fil, groupes,
   appels caméra Premium, international/Pride, live (préparé, désactivé).
   Chaque fonction affiche un message clair tant que son script SQL
   (phases 7 à 11) n'a pas été exécuté dans Supabase. Aucun courriel,
   aucune coordonnée exacte, aucune prostitution, chat privé inchangé. */
(function(){
'use strict';
var LANGS=['fr','en','es','pt','de','it','nl','zh','ja','ko','ar','hi'];
function lang(){var l=(window.EnviesI18n&&window.EnviesI18n.lang)||'fr';return LANGS.indexOf(l)>=0?l:'fr';}
/* [fr,en,es,pt,de,it,nl,zh,ja,ko,ar,hi] */
var T={
community:['🌈 Communauté','🌈 Community','🌈 Comunidad','🌈 Comunidade','🌈 Community','🌈 Comunità','🌈 Community','🌈 社区','🌈 コミュニティ','🌈 커뮤니티','🌈 المجتمع','🌈 समुदाय'],
map:['🗺️ Proches','🗺️ Nearby','🗺️ Cerca','🗺️ Perto','🗺️ In der Nähe','🗺️ Vicini','🗺️ In de buurt','🗺️ 附近','🗺️ 近く','🗺️ 근처','🗺️ القريبون','🗺️ आस-पास'],
feed:['📸 Fil & stories','📸 Feed & stories','📸 Muro e historias','📸 Feed e stories','📸 Feed & Stories','📸 Feed e storie','📸 Feed & stories','📸 动态与故事','📸 フィードとストーリー','📸 피드와 스토리','📸 الخلاصة والقصص','📸 फ़ीड और स्टोरी'],
groups:['👥 Groupes','👥 Groups','👥 Grupos','👥 Grupos','👥 Gruppen','👥 Gruppi','👥 Groepen','👥 群组','👥 グループ','👥 그룹','👥 المجموعات','👥 समूह'],
calls:['📹 Appels VIP','📹 VIP calls','📹 Llamadas VIP','📹 Chamadas VIP','📹 VIP-Anrufe','📹 Chiamate VIP','📹 VIP-gesprekken','📹 VIP 通话','📹 VIP通話','📹 VIP 통화','📹 مكالمات VIP','📹 VIP कॉल'],
intl:['🌍 International','🌍 International','🌍 Internacional','🌍 Internacional','🌍 International','🌍 Internazionale','🌍 Internationaal','🌍 国际','🌍 国際','🌍 국제','🌍 دولي','🌍 अंतरराष्ट्रीय'],
live:['🔴 Live','🔴 Live','🔴 En vivo','🔴 Ao vivo','🔴 Live','🔴 Live','🔴 Live','🔴 直播','🔴 ライブ','🔴 라이브','🔴 بث مباشر','🔴 लाइव'],
notReady:['Pas encore activé : le script SQL de cette phase doit être exécuté dans Supabase. Le reste de l’application fonctionne normalement.','Not activated yet: this phase SQL script must be run in Supabase. The rest of the app works normally.','Aún no activado: el script SQL de esta fase debe ejecutarse en Supabase. El resto funciona normalmente.','Ainda não ativado: o script SQL desta fase deve ser executado no Supabase. O resto funciona normalmente.','Noch nicht aktiviert: Das SQL-Skript dieser Phase muss in Supabase ausgeführt werden. Der Rest funktioniert normal.','Non ancora attivo: lo script SQL di questa fase va eseguito in Supabase. Il resto funziona normalmente.','Nog niet geactiveerd: het SQL-script van deze fase moet in Supabase worden uitgevoerd. De rest werkt normaal.','尚未启用：需要在 Supabase 中运行此阶段的 SQL 脚本。应用其余部分正常运行。','まだ有効化されていません：このフェーズのSQLをSupabaseで実行してください。他は正常に動作します。','아직 활성화되지 않았습니다: 이 단계의 SQL 스크립트를 Supabase에서 실행해야 합니다. 나머지는 정상 작동합니다.','غير مفعّل بعد: يجب تنفيذ سكربت SQL لهذه المرحلة في Supabase. باقي التطبيق يعمل عاديًا.','अभी सक्रिय नहीं: इस चरण की SQL स्क्रिप्ट Supabase में चलानी होगी। बाकी ऐप सामान्य है।'],
needApproved:['Ton profil doit être approuvé pour utiliser la Communauté.','Your profile must be approved to use Community.','Tu perfil debe estar aprobado para usar la Comunidad.','Seu perfil precisa ser aprovado para usar a Comunidade.','Dein Profil muss genehmigt sein, um die Community zu nutzen.','Il tuo profilo deve essere approvato per usare la Comunità.','Je profiel moet goedgekeurd zijn om Community te gebruiken.','你的资料必须获批才能使用社区。','コミュニティを使うにはプロフィールの承認が必要です。','커뮤니티를 사용하려면 프로필 승인이 필요합니다.','يجب اعتماد ملفك لاستخدام المجتمع.','समुदाय उपयोग के लिए प्रोफ़ाइल स्वीकृत होना चाहिए।'],
mapIntro:['Zones approximatives seulement : aucun point exact, aucune coordonnée envoyée à ton téléphone, aucune carte externe. Tu vois les membres proches seulement si tu acceptes aussi d’apparaître, en zone.','Approximate zones only: no exact point, no coordinates sent to your phone, no external map. You see nearby members only if you also agree to appear, as a zone.','Solo zonas aproximadas: sin punto exacto, sin coordenadas en tu teléfono, sin mapa externo. Ves miembros cercanos solo si aceptas aparecer, como zona.','Somente zonas aproximadas: nenhum ponto exato, nenhuma coordenada no seu telefone, nenhum mapa externo. Você vê membros próximos só se aceitar aparecer, como zona.','Nur ungefähre Zonen: kein genauer Punkt, keine Koordinaten auf deinem Handy, keine externe Karte. Du siehst Mitglieder in der Nähe nur, wenn du auch als Zone erscheinst.','Solo zone approssimative: nessun punto esatto, nessuna coordinata sul telefono, nessuna mappa esterna. Vedi i vicini solo se accetti di apparire, come zona.','Alleen benaderende zones: geen exact punt, geen coördinaten op je telefoon, geen externe kaart. Je ziet leden in de buurt alleen als je ook als zone verschijnt.','仅显示大致区域：无确切位置、无坐标发送到手机、无外部地图。只有你也同意以区域形式出现时，才能看到附近会员。','大まかなゾーンのみ：正確な地点なし、座標は送信されず、外部地図もありません。自分もゾーンとして表示される場合のみ近くの会員が見えます。','대략적인 구역만 표시: 정확한 위치 없음, 좌표 전송 없음, 외부 지도 없음. 본인도 구역으로 표시될 때만 근처 회원을 볼 수 있습니다.','مناطق تقريبية فقط: لا نقطة دقيقة، لا إحداثيات تُرسل لهاتفك، لا خريطة خارجية. ترى القريبين فقط إذا وافقت على الظهور كمنطقة.','केवल अनुमानित ज़ोन: कोई सटीक बिंदु नहीं, फ़ोन पर कोई निर्देशांक नहीं, कोई बाहरी मानचित्र नहीं। आप भी ज़ोन के रूप में दिखें तभी पास के सदस्य दिखेंगे।'],
mapOptIn:['Apparaître sur la carte des proches (zone approximative)','Appear on the nearby map (approximate zone)','Aparecer en el mapa de cercanos (zona aproximada)','Aparecer no mapa de próximos (zona aproximada)','Auf der Karte in der Nähe erscheinen (ungefähre Zone)','Apparire sulla mappa dei vicini (zona approssimativa)','Verschijnen op de kaart in de buurt (benaderende zone)','出现在附近地图上（大致区域）','近くの地図に表示する（大まかなゾーン）','근처 지도에 표시하기 (대략 구역)','الظهور على خريطة القريبين (منطقة تقريبية)','पास के मानचित्र पर दिखना (अनुमानित ज़ोन)'],
radius:['Rayon','Radius','Radio','Raio','Radius','Raggio','Straal','半径','半径','반경','النطاق','दायरा'],
search:['Rechercher','Search','Buscar','Buscar','Suchen','Cerca','Zoeken','搜索','検索','검색','بحث','खोजें'],
refresh:['Actualiser','Refresh','Actualizar','Atualizar','Aktualisieren','Aggiorna','Vernieuwen','刷新','更新','새로고침','تحديث','ताज़ा करें'],
noNearby:['Aucun membre proche visible pour le moment dans ce rayon.','No nearby member visible right now in this radius.','Ningún miembro cercano visible por ahora en este radio.','Nenhum membro próximo visível agora neste raio.','Gerade kein Mitglied in der Nähe in diesem Radius sichtbar.','Nessun membro vicino visibile ora in questo raggio.','Geen lid in de buurt zichtbaar binnen deze straal.','此半径内目前没有可见的附近会员。','この半径内に表示できる近くの会員はいません。','이 반경 안에 보이는 근처 회원이 없습니다.','لا عضو قريب ظاهر حاليًا في هذا النطاق.','इस दायरे में अभी कोई पास का सदस्य नहीं दिख रहा।'],
approx:['≈','≈','≈','≈','≈','≈','≈','≈','≈','≈','≈','≈'],
report:['🚨 Signaler','🚨 Report','🚨 Denunciar','🚨 Denunciar','🚨 Melden','🚨 Segnala','🚨 Melden','🚨 举报','🚨 通報','🚨 신고','🚨 إبلاغ','🚨 रिपोर्ट'],
reportEscort:['🚫 Escorte / prostitution','🚫 Escort / prostitution','🚫 Escort / prostitución','🚫 Acompanhante / prostituição','🚫 Escort / Prostitution','🚫 Escort / prostituzione','🚫 Escort / prostitutie','🚫 陪护/卖淫','🚫 エスコート/売春','🚫 에스코트/성매매','🚫 مرافقة / دعارة','🚫 एस्कॉर्ट / वेश्यावृत्ति'],
block:['🚫 Bloquer','🚫 Block','🚫 Bloquear','🚫 Bloquear','🚫 Blockieren','🚫 Blocca','🚫 Blokkeren','🚫 拉黑','🚫 ブロック','🚫 차단','🚫 حظر','🚫 ब्लॉक'],
feedIntro:['Publications et stories modérées avant d’être visibles. Photo jointe = seulement une de tes photos publiques déjà approuvées (visage visible, aucun nu). Story visible 24 h après approbation. Aucune prostitution.','Posts and stories are moderated before becoming visible. Attached photo = only one of your already approved public photos (face visible, no nudity). Story visible 24h after approval. No prostitution.','Publicaciones e historias moderadas antes de ser visibles. Foto adjunta = solo una foto pública ya aprobada (rostro visible, sin desnudez). Historia visible 24 h tras aprobación. Sin prostitución.','Publicações e stories moderados antes de ficarem visíveis. Foto anexada = só uma foto pública já aprovada (rosto visível, sem nudez). Story visível 24 h após aprovação. Sem prostituição.','Beiträge und Stories werden vor der Sichtbarkeit moderiert. Foto = nur ein bereits genehmigtes öffentliches Foto (Gesicht sichtbar, keine Nacktheit). Story 24 Std. nach Genehmigung. Keine Prostitution.','Post e storie moderati prima di essere visibili. Foto = solo una tua foto pubblica già approvata (viso visibile, nessuna nudità). Storia visibile 24 h dopo approvazione. Nessuna prostituzione.','Posts en stories worden gemodereerd vóór zichtbaarheid. Foto = alleen een al goedgekeurde openbare foto (gezicht zichtbaar, geen naaktheid). Story 24 u na goedkeuring. Geen prostitutie.','帖子和故事在可见前先审核。附图只能是你已获批的公开照片（露脸、无裸露）。故事获批后显示24小时。禁止卖淫。','投稿とストーリーは表示前に審査されます。写真は承認済み公開写真のみ（顔が見える、裸なし）。ストーリーは承認後24時間表示。売春禁止。','게시물과 스토리는 공개 전 검수됩니다. 사진은 이미 승인된 공개 사진만(얼굴 보임, 노출 없음). 스토리는 승인 후 24시간 표시. 성매매 금지.','المنشورات والقصص تُراجع قبل الظهور. الصورة المرفقة = صورة عامة معتمدة فقط (وجه ظاهر، بلا عُري). القصة تظهر 24 ساعة بعد الاعتماد. لا دعارة.','पोस्ट और स्टोरी दिखने से पहले मॉडरेट होती हैं। फ़ोटो = केवल स्वीकृत सार्वजनिक फ़ोटो (चेहरा दिखे, नग्नता नहीं)। स्टोरी स्वीकृति के बाद 24 घंटे। वेश्यावृत्ति नहीं।'],
writePost:['Écris ta publication… (modérée avant visibilité)','Write your post… (moderated before visibility)','Escribe tu publicación… (moderada antes de ser visible)','Escreva sua publicação… (moderada antes de ficar visível)','Schreibe deinen Beitrag… (vor Sichtbarkeit moderiert)','Scrivi il tuo post… (moderato prima della visibilità)','Schrijf je post… (gemodereerd vóór zichtbaarheid)','写下你的帖子…（可见前审核）','投稿を書く…（表示前に審査）','게시물 작성… (공개 전 검수)','اكتب منشورك… (يُراجع قبل الظهور)','अपनी पोस्ट लिखें… (दिखने से पहले मॉडरेशन)'],
asStory:['Publier comme story 24 h','Publish as 24h story','Publicar como historia 24 h','Publicar como story 24 h','Als 24-Std.-Story veröffentlichen','Pubblica come storia 24 h','Publiceren als 24u-story','发布为24小时故事','24時間ストーリーとして投稿','24시간 스토리로 게시','نشر كقصة 24 ساعة','24 घंटे स्टोरी के रूप में पोस्ट करें'],
publish:['Publier (en attente de modération)','Publish (pending moderation)','Publicar (pendiente de moderación)','Publicar (aguardando moderação)','Veröffentlichen (Moderation ausstehend)','Pubblica (in attesa di moderazione)','Publiceren (wacht op moderatie)','发布（等待审核）','投稿（審査待ち）','게시 (검수 대기)','نشر (بانتظار المراجعة)','पोस्ट करें (मॉडरेशन लंबित)'],
noPhoto:['Aucune photo jointe','No photo attached','Sin foto adjunta','Nenhuma foto anexada','Kein Foto angehängt','Nessuna foto allegata','Geen foto bijgevoegd','不附照片','写真なし','사진 없음','بدون صورة','कोई फ़ोटो नहीं'],
stories:['Stories 24 h','24h stories','Historias 24 h','Stories 24 h','24-Std.-Stories','Storie 24 h','24u-stories','24小时故事','24時間ストーリー','24시간 스토리','قصص 24 ساعة','24 घंटे स्टोरी'],
myPosts:['Mes publications','My posts','Mis publicaciones','Minhas publicações','Meine Beiträge','I miei post','Mijn posts','我的帖子','自分の投稿','내 게시물','منشوراتي','मेरी पोस्ट'],
emptyFeed:['Rien de publié pour le moment.','Nothing published yet.','Nada publicado por ahora.','Nada publicado ainda.','Noch nichts veröffentlicht.','Niente pubblicato per ora.','Nog niets gepubliceerd.','暂无内容。','まだ投稿がありません。','아직 게시물이 없습니다.','لا شيء منشور بعد.','अभी कुछ पोस्ट नहीं।'],
comment:['Commenter (modéré avant visibilité)','Comment (moderated before visibility)','Comentar (moderado antes de ser visible)','Comentar (moderado antes de ficar visível)','Kommentieren (vor Sichtbarkeit moderiert)','Commenta (moderato prima della visibilità)','Reageren (gemodereerd vóór zichtbaarheid)','评论（可见前审核）','コメント（表示前に審査）','댓글 (공개 전 검수)','تعليق (يُراجع قبل الظهور)','टिप्पणी (दिखने से पहले मॉडरेशन)'],
send:['Envoyer','Send','Enviar','Enviar','Senden','Invia','Verzenden','发送','送信','보내기','إرسال','भेजें'],
groupsIntro:['Groupes thématiques modérés, séparés du chat privé 1-à-1. Un groupe proposé et chaque message doivent être approuvés avant d’apparaître. Aucune prostitution.','Moderated topic groups, separate from private 1-to-1 chat. A proposed group and every message must be approved before appearing. No prostitution.','Grupos temáticos moderados, separados del chat privado 1 a 1. Un grupo propuesto y cada mensaje deben aprobarse antes de aparecer. Sin prostitución.','Grupos temáticos moderados, separados do chat privado 1 a 1. Um grupo proposto e cada mensagem precisam de aprovação antes de aparecer. Sem prostituição.','Moderierte Themengruppen, getrennt vom privaten 1-zu-1-Chat. Eine vorgeschlagene Gruppe und jede Nachricht müssen vor Erscheinen genehmigt werden. Keine Prostitution.','Gruppi tematici moderati, separati dalla chat privata 1 a 1. Un gruppo proposto e ogni messaggio devono essere approvati prima di apparire. Nessuna prostituzione.','Gemodereerde themagroepen, apart van privé 1-op-1 chat. Een voorgestelde groep en elk bericht moeten worden goedgekeurd vóór verschijning. Geen prostitutie.','主题群组经审核，与1对1私聊分开。提议的群组和每条消息在出现前都须获批。禁止卖淫。','テーマ別グループは審査制で、1対1のプライベートチャットとは別です。提案グループと各メッセージは表示前に承認が必要です。売春禁止。','주제 그룹은 검수되며 1:1 개인 채팅과 분리됩니다. 제안 그룹과 모든 메시지는 표시 전 승인이 필요합니다. 성매매 금지.','مجموعات موضوعية مُراجعة، منفصلة عن المحادثة الخاصة 1-لـ1. المجموعة المقترحة وكل رسالة تحتاج اعتمادًا قبل الظهور. لا دعارة.','थीम समूह मॉडरेटेड हैं, निजी 1-से-1 चैट से अलग। प्रस्तावित समूह और हर संदेश दिखने से पहले स्वीकृत होना चाहिए। वेश्यावृत्ति नहीं।'],
proposeGroup:['Proposer un groupe (modéré)','Propose a group (moderated)','Proponer un grupo (moderado)','Propor um grupo (moderado)','Gruppe vorschlagen (moderiert)','Proponi un gruppo (moderato)','Groep voorstellen (gemodereerd)','提议群组（审核）','グループを提案（審査）','그룹 제안 (검수)','اقتراح مجموعة (تُراجع)','समूह प्रस्तावित करें (मॉडरेशन)'],
groupName:['Nom du groupe','Group name','Nombre del grupo','Nome do grupo','Gruppenname','Nome del gruppo','Groepsnaam','群组名称','グループ名','그룹 이름','اسم المجموعة','समूह का नाम'],
groupDesc:['Description','Description','Descripción','Descrição','Beschreibung','Descrizione','Beschrijving','描述','説明','설명','الوصف','विवरण'],
join:['Rejoindre','Join','Unirse','Entrar','Beitreten','Iscriviti','Deelnemen','加入','参加','가입','انضمام','शामिल हों'],
leave:['Quitter','Leave','Salir','Sair','Verlassen','Lascia','Verlaten','退出','退出','나가기','مغادرة','छोड़ें'],
members:['membres','members','miembros','membros','Mitglieder','membri','leden','位会员','人の会員','명의 회원','أعضاء','सदस्य'],
writeGroup:['Écris dans le groupe… (modéré avant visibilité)','Write in the group… (moderated before visibility)','Escribe en el grupo… (moderado antes de ser visible)','Escreva no grupo… (moderado antes de ficar visível)','Schreibe in der Gruppe… (vor Sichtbarkeit moderiert)','Scrivi nel gruppo… (moderato prima della visibilità)','Schrijf in de groep… (gemodereerd vóór zichtbaarheid)','在群组中发言…（可见前审核）','グループに書く…（表示前に審査）','그룹에 쓰기… (공개 전 검수)','اكتب في المجموعة… (يُراجع قبل الظهور)','समूह में लिखें… (दिखने से पहले मॉडरेशन)'],
pending:['en attente','pending','pendiente','pendente','ausstehend','in attesa','in behandeling','待审核','審査待ち','대기 중','قيد الانتظار','लंबित'],
approve:['Approuver','Approve','Aprobar','Aprovar','Genehmigen','Approva','Goedkeuren','批准','承認','승인','اعتماد','स्वीकृत करें'],
reject:['Refuser','Reject','Rechazar','Recusar','Ablehnen','Rifiuta','Afwijzen','拒绝','却下','거절','رفض','अस्वीकार करें'],
callsIntro:['Appels caméra privés entre matchs réciproques, seulement si les deux sont Premium/VIP et si la personne appelée accepte. Aucun enregistrement par l’application. Sans serveur TURN pour le moment, certains réseaux peuvent empêcher la connexion.','Private camera calls between reciprocal matches, only if both are Premium/VIP and the called person accepts. No recording by the app. Without a TURN server for now, some networks may block the connection.','Llamadas con cámara privadas entre matches recíprocos, solo si ambos son Premium/VIP y la persona llamada acepta. Sin grabación por la app. Sin servidor TURN por ahora, algunas redes pueden impedir la conexión.','Chamadas de câmera privadas entre matches recíprocos, só se os dois forem Premium/VIP e a pessoa chamada aceitar. Sem gravação pelo app. Sem servidor TURN por enquanto, algumas redes podem impedir a conexão.','Private Kamera-Anrufe zwischen gegenseitigen Matches, nur wenn beide Premium/VIP sind und die angerufene Person annimmt. Keine Aufzeichnung durch die App. Ohne TURN-Server können manche Netzwerke die Verbindung verhindern.','Chiamate con fotocamera private tra match reciproci, solo se entrambi sono Premium/VIP e la persona chiamata accetta. Nessuna registrazione dall’app. Senza server TURN per ora, alcune reti possono impedire la connessione.','Privé cameragesprekken tussen wederzijdse matches, alleen als beiden Premium/VIP zijn en de gebelde persoon accepteert. Geen opname door de app. Zonder TURN-server kunnen sommige netwerken de verbinding blokkeren.','仅限互配会员之间的私密视频通话，且双方均为 Premium/VIP 并经被叫方接受。应用不录制。目前无 TURN 服务器，某些网络可能无法连接。','相互マッチ間のプライベートカメラ通話。両者がPremium/VIPで、相手が承諾した場合のみ。アプリは録画しません。TURNサーバーがないため、一部ネットワークでは接続できない場合があります。','상호 매치 간 개인 카메라 통화, 둘 다 Premium/VIP이고 상대가 수락할 때만. 앱은 녹화하지 않습니다. TURN 서버가 없어 일부 네트워크에서는 연결이 안 될 수 있습니다.','مكالمات كاميرا خاصة بين المتطابقين، فقط إذا كان الطرفان Premium/VIP وقبل الطرف المُتصل به. لا تسجيل من التطبيق. بدون خادم TURN حاليًا، قد تمنع بعض الشبكات الاتصال.','पारस्परिक मैचों के बीच निजी कैमरा कॉल, केवल जब दोनों Premium/VIP हों और बुलाया गया व्यक्ति स्वीकार करे। ऐप रिकॉर्ड नहीं करता। TURN सर्वर न होने से कुछ नेटवर्क कनेक्शन रोक सकते हैं।'],
callBtn:['📹 Appeler','📹 Call','📹 Llamar','📹 Ligar','📹 Anrufen','📹 Chiama','📹 Bellen','📹 呼叫','📹 通話','📹 통화','📹 اتصال','📹 कॉल करें'],
noMatch:['Aucun match pour le moment. Les appels se font entre matchs Premium/VIP.','No match yet. Calls are between Premium/VIP matches.','Sin match por ahora. Las llamadas son entre matches Premium/VIP.','Nenhum match ainda. Chamadas são entre matches Premium/VIP.','Noch kein Match. Anrufe sind zwischen Premium/VIP-Matches.','Nessun match per ora. Le chiamate sono tra match Premium/VIP.','Nog geen match. Gesprekken zijn tussen Premium/VIP-matches.','暂无匹配。通话在 Premium/VIP 匹配之间进行。','まだマッチがありません。通話はPremium/VIPマッチ間です。','아직 매치가 없습니다. 통화는 Premium/VIP 매치 간에 합니다.','لا تطابق بعد. المكالمات بين متطابقين Premium/VIP.','अभी कोई मैच नहीं। कॉल Premium/VIP मैचों के बीच होती है।'],
incoming:['📹 Appel caméra entrant de','📹 Incoming camera call from','📹 Llamada con cámara entrante de','📹 Chamada de câmera recebida de','📹 Eingehender Kamera-Anruf von','📹 Chiamata con fotocamera in arrivo da','📹 Inkomend cameragesprek van','📹 收到视频通话，来自','📹 カメラ通話の着信：','📹 카메라 통화 수신:','📹 مكالمة كاميرا واردة من','📹 कैमरा कॉल आ रही है:'],
accept:['Accepter','Accept','Aceptar','Aceitar','Annehmen','Accetta','Accepteren','接受','承諾','수락','قبول','स्वीकार करें'],
decline:['Refuser','Decline','Rechazar','Recusar','Ablehnen','Rifiuta','Weigeren','拒绝','拒否','거절','رفض','अस्वीकार करें'],
hangup:['Raccrocher','Hang up','Colgar','Desligar','Auflegen','Riaggancia','Ophangen','挂断','切る','종료','إنهاء','कॉल समाप्त करें'],
mute:['Micro','Mic','Micrófono','Microfone','Mikrofon','Microfono','Microfoon','麦克风','マイク','마이크','الميكروفون','माइक'],
camera:['Caméra','Camera','Cámara','Câmera','Kamera','Fotocamera','Camera','摄像头','カメラ','카메라','الكاميرا','कैमरा'],
calling:['Appel en cours… en attente de réponse.','Calling… waiting for answer.','Llamando… esperando respuesta.','Ligando… aguardando resposta.','Anruf läuft… warte auf Antwort.','Chiamata in corso… in attesa di risposta.','Bellen… wachten op antwoord.','正在呼叫…等待接听。','発信中…応答待ち。','통화 중… 응답 대기.','جارٍ الاتصال… بانتظار الرد.','कॉल हो रही है… जवाब का इंतज़ार।'],
intlIntro:['Langues de l’interface, pays/ville d’affichage, fuseau horaire, devise d’affichage et badge Pride opt-in. Le prix Premium de référence reste 14,99 $/mois; les conversions sont indicatives et aucun paiement n’est branché.','Interface languages, display country/city, timezone, display currency and opt-in Pride badge. Reference Premium price stays 14.99 $/month; conversions are indicative and no payment is connected.','Idiomas, país/ciudad de visualización, zona horaria, moneda de visualización y distintivo Pride opcional. Precio Premium de referencia: 14,99 $/mes; conversiones indicativas, sin pago conectado.','Idiomas, país/cidade de exibição, fuso horário, moeda de exibição e selo Pride opcional. Preço Premium de referência: 14,99 $/mês; conversões indicativas, sem pagamento conectado.','Sprachen, Anzeige-Land/Stadt, Zeitzone, Anzeige-Währung und optionales Pride-Badge. Premium-Referenzpreis: 14,99 $/Monat; Umrechnungen sind Richtwerte, keine Zahlung verbunden.','Lingue, paese/città di visualizzazione, fuso orario, valuta di visualizzazione e badge Pride facoltativo. Prezzo Premium di riferimento: 14,99 $/mese; conversioni indicative, nessun pagamento collegato.','Talen, weergaveland/-stad, tijdzone, weergavevaluta en optionele Pride-badge. Premium-referentieprijs: 14,99 $/maand; omrekeningen indicatief, geen betaling verbonden.','界面语言、显示国家/城市、时区、显示货币和可选 Pride 徽章。Premium 参考价仍为 14.99 $/月；换算仅供参考，未接入支付。','表示言語、国/都市、タイムゾーン、表示通貨、任意のPrideバッジ。Premium参考価格は14.99 $/月。換算は目安で、支払いは未接続です。','언어, 표시 국가/도시, 시간대, 표시 통화, 선택형 Pride 배지. Premium 기준 가격은 월 14.99 $이며 환산은 참고용, 결제는 연결되지 않았습니다.','لغات الواجهة، بلد/مدينة العرض، المنطقة الزمنية، عملة العرض وشارة Pride اختيارية. سعر Premium المرجعي 14.99 $/شهر؛ التحويلات تقريبية ولا دفع متصل.','भाषाएँ, प्रदर्शन देश/शहर, समय क्षेत्र, प्रदर्शन मुद्रा और वैकल्पिक Pride बैज। Premium संदर्भ मूल्य 14.99 $/माह; रूपांतरण indicative है, भुगतान जुड़ा नहीं है।'],
country:['Pays (code, ex. CA)','Country (code, e.g. CA)','País (código, ej. CA)','País (código, ex. CA)','Land (Code, z. B. CA)','Paese (codice, es. CA)','Land (code, bijv. CA)','国家（代码，如 CA）','国（コード、例 CA）','국가 (코드, 예 CA)','البلد (رمز، مثال CA)','देश (कोड, जैसे CA)'],
cityDisplay:['Ville d’affichage approximative','Approximate display city','Ciudad de visualización aproximada','Cidade de exibição aproximada','Ungefähre Anzeige-Stadt','Città di visualizzazione approssimativa','Benaderende weergavestad','大致显示城市','大まかな表示都市','대략적인 표시 도시','مدينة عرض تقريبية','अनुमानित प्रदर्शन शहर'],
timezone:['Fuseau horaire','Timezone','Zona horaria','Fuso horário','Zeitzone','Fuso orario','Tijdzone','时区','タイムゾーン','시간대','المنطقة الزمنية','समय क्षेत्र'],
currency:['Devise d’affichage Premium','Premium display currency','Moneda de visualización Premium','Moeda de exibição Premium','Premium-Anzeige-Währung','Valuta di visualizzazione Premium','Premium-weergavevaluta','Premium 显示货币','Premium表示通貨','Premium 표시 통화','عملة عرض Premium','Premium प्रदर्शन मुद्रा'],
prideBadge:['Afficher mon badge Pride 🌈 (opt-in, ne révèle pas une orientation masquée)','Show my Pride badge 🌈 (opt-in, does not reveal a hidden orientation)','Mostrar mi distintivo Pride 🌈 (opcional, no revela una orientación oculta)','Mostrar meu selo Pride 🌈 (opcional, não revela orientação oculta)','Mein Pride-Badge 🌈 zeigen (opt-in, enthüllt keine verborgene Orientierung)','Mostra il mio badge Pride 🌈 (facoltativo, non rivela un orientamento nascosto)','Mijn Pride-badge 🌈 tonen (opt-in, onthult geen verborgen oriëntatie)','显示我的 Pride 徽章 🌈（可选，不会泄露隐藏的取向）','Prideバッジ🌈を表示（任意、隠した指向は明かしません）','Pride 배지 🌈 표시 (선택, 숨긴 지향을 드러내지 않음)','إظهار شارة Pride 🌈 (اختياري، لا يكشف توجهًا مخفيًا)','मेरा Pride बैज 🌈 दिखाएँ (वैकल्पिक, छिपा रुझान नहीं बताता)'],
save:['Enregistrer','Save','Guardar','Salvar','Speichern','Salva','Opslaan','保存','保存','저장','حفظ','सहेजें'],
saved:['Enregistré.','Saved.','Guardado.','Salvo.','Gespeichert.','Salvato.','Opgeslagen.','已保存。','保存しました。','저장되었습니다.','تم الحفظ.','सहेजा गया।'],
liveIntro:['Live vidéo : préparé mais désactivé. Un vrai live demande un serveur vidéo (SFU), de la modération en direct, des règles 18+ et un budget par minute de diffusion. Aucun faux live n’est affiché.','Live video: prepared but disabled. Real live needs a video server (SFU), live moderation, 18+ rules and a per-minute streaming budget. No fake live is shown.','Video en vivo: preparado pero desactivado. Un vivo real necesita servidor de video (SFU), moderación en directo, reglas 18+ y presupuesto por minuto. Sin vivo falso.','Vídeo ao vivo: preparado mas desativado. Live de verdade precisa de servidor de vídeo (SFU), moderação ao vivo, regras 18+ e orçamento por minuto. Nenhum live falso.','Live-Video: vorbereitet, aber deaktiviert. Echtes Live braucht Video-Server (SFU), Live-Moderation, 18+-Regeln und Budget pro Minute. Kein falsches Live.','Video live: preparato ma disattivato. Un vero live richiede server video (SFU), moderazione in diretta, regole 18+ e budget al minuto. Nessun falso live.','Live video: voorbereid maar uitgeschakeld. Echte live vereist videoserver (SFU), live-moderatie, 18+-regels en budget per minuut. Geen nep-live.','直播视频：已准备但未启用。真正的直播需要视频服务器（SFU）、实时审核、18+规则和按分钟预算。不显示假直播。','ライブ動画：準備中ですが無効です。本当のライブには動画サーバー（SFU）、ライブ審査、18+ルール、分単位の予算が必要です。偽ライブは表示しません。','라이브 영상: 준비됐지만 비활성화. 실제 라이브에는 영상 서버(SFU), 실시간 검수, 18+ 규칙, 분당 예산이 필요합니다. 가짜 라이브는 없습니다.','فيديو مباشر: مُجهّز لكنه معطّل. البث الحقيقي يحتاج خادم فيديو (SFU) ومراجعة مباشرة وقواعد 18+ وميزانية بالدقيقة. لا بث وهمي.','लाइव वीडियो: तैयार लेकिन बंद। असली लाइव के लिए वीडियो सर्वर (SFU), लाइव मॉडरेशन, 18+ नियम और प्रति मिनट बजट चाहिए। कोई नकली लाइव नहीं।'],
done:['C’est fait.','Done.','Hecho.','Feito.','Erledigt.','Fatto.','Klaar.','完成。','完了しました。','완료되었습니다.','تم.','हो गया।'],
error:['Erreur','Error','Error','Erro','Fehler','Errore','Fout','错误','エラー','오류','خطأ','त्रुटि']
};
function tr(k){var a=T[k];if(!a)return k;var i=LANGS.indexOf(lang());return a[i]||a[0];}
function esc(v){return typeof escapeHtml==='function'?escapeHtml(v):String(v==null?'':v).replace(/[&<>"]/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c];});}
function el(id){return document.getElementById(id);}
function rpc(name,args){return client.rpc(name,args||{});}
function isMissing(e){return typeof isMissingFunction==='function'&&isMissingFunction(e);}
function errText(e){if(isMissing(e))return tr('notReady');var d=(typeof cleanErrorDetail==='function')?cleanErrorDetail(e):{code:'',message:(e&&e.message)||''};return tr('error')+(d.code?' ('+d.code+')':'')+' : '+(d.message||'');}
function msg(id,text,ok){var n=el(id);if(n){n.textContent=text;n.className='msg '+(ok?'ok':'err');}}
var ready={7:null,8:null,9:null,10:null,11:null};
function probe(phase){if(ready[phase]!==null)return Promise.resolve(ready[phase]);
 return rpc('phase'+phase+'_ready').then(function(r){ready[phase]=!r.error;return ready[phase];}).catch(function(){ready[phase]=false;return false;});}

var RATES={CAD:1,USD:0.71,EUR:0.65,GBP:0.56,AUD:1.08,JPY:110,CHF:0.61,MXN:13.5,BRL:3.9,INR:63,KRW:980};
var prideMap={};
function prideBadgeHtml(id){var t=prideMap[id];if(!t||t==='none')return '';
 var g={rainbow:'linear-gradient(90deg,#e40303,#ff8c00,#ffed00,#008026,#244ee0,#732982)',
 bi:'linear-gradient(90deg,#d60270,#9b4f96,#0038a8)',
 trans:'linear-gradient(90deg,#5bcefa,#f5a9b8,#fff,#f5a9b8,#5bcefa)',
 queer:'linear-gradient(90deg,#b57edc,#fff,#4a8123)'}[t]||'';
 return ' <span class="prideBadge" style="background:'+g+'" title="Pride">🌈</span>';}
function loadPride(ids){ids=(ids||[]).filter(Boolean);if(!ids.length)return Promise.resolve();
 return probe(11).then(function(ok){if(!ok)return;
  return rpc('pride_badges',{p_member_ids:ids.slice(0,100)}).then(function(r){
   (r.data||[]).forEach(function(x){prideMap[x.member_id]=x.pride_theme;});});}).catch(function(){});}
function reportButtons(id,pseudo){
 return '<div class="commActions"><button type="button" class="secondary" data-comm-report="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('report')+'</button>'
 +'<button type="button" class="dangerGhost" data-comm-escort="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('reportEscort')+'</button>'
 +'<button type="button" class="dangerGhost" data-comm-block="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('block')+'</button></div>';}
function bindReportButtons(root,after){
 root.querySelectorAll('[data-comm-report]').forEach(function(b){b.onclick=function(){
  if(typeof openReport==='function')openReport({profile_id:b.dataset.commReport,pseudo:b.dataset.pseudo},'commMsg');};});
 root.querySelectorAll('[data-comm-escort]').forEach(function(b){b.onclick=function(){
  if(typeof openReport==='function')openReport({profile_id:b.dataset.commEscort,pseudo:b.dataset.pseudo},'commMsg','prostitution-escorte');};});
 root.querySelectorAll('[data-comm-block]').forEach(function(b){b.onclick=function(){
  if(!confirm(tr('block')+' '+b.dataset.pseudo+' ?'))return;
  rpc('block_profile',{p_target_id:b.dataset.commBlock}).then(function(r){
   if(r.error){msg('commMsg',errText(r.error),false);return;}
   msg('commMsg',tr('done'),true);if(after)after();});};});
}

function buildUI(){
 if(el('communityCard'))return;
 var style=document.createElement('style');
 style.textContent='.prideBar{height:6px;border-radius:99px;background:linear-gradient(90deg,#e40303,#ff8c00,#ffed00,#008026,#244ee0,#732982);margin:10px 0}'
 +'.commTabs{display:flex;flex-wrap:wrap;gap:6px;margin:12px 0}.commTabs button{width:auto;flex:1 1 30%;margin:0;padding:10px 6px;font-size:14px;background:#2a2a2f}'
 +'.commTabs button.active{background:linear-gradient(90deg,#d90416,#ff5a1f)}'
 +'.commActions{display:flex;flex-wrap:wrap;gap:6px;margin-top:8px}.commActions button{width:auto;flex:1 1 30%;margin:0;padding:9px 6px;font-size:13px}'
 +'.prideBadge{display:inline-block;padding:1px 7px;border-radius:99px;font-size:12px;vertical-align:middle}'
 +'.radar{position:relative;width:min(320px,90vw);aspect-ratio:1;margin:14px auto;border-radius:50%;border:2px solid #ff2a2a88;background:radial-gradient(circle,#ff2a2a14 0 24%,transparent 25% 49%,#ff2a2a14 50% 74%,transparent 75%),#141417}'
 +'.radarDot{position:absolute;transform:translate(-50%,-50%);background:#2a2a2f;border:1px solid #ff5a1f;border-radius:99px;padding:2px 8px;font-size:12px;font-weight:800;white-space:nowrap}'
 +'.radarCenter{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);font-size:22px}'
 +'.storyRow{display:flex;gap:10px;overflow-x:auto;padding:8px 2px}.storyBubble{flex:0 0 auto;width:110px;text-align:center}'
 +'.storyBubble img{width:74px;height:74px;object-fit:cover;border-radius:50%;border:3px solid transparent;background:linear-gradient(#1d1d21,#1d1d21) padding-box,linear-gradient(45deg,#e40303,#ff8c00,#ffed00,#008026,#244ee0,#732982) border-box}'
 +'.callVideos{display:grid;grid-template-columns:1fr 1fr;gap:8px}.callVideos video{width:100%;border-radius:14px;background:#000;aspect-ratio:3/4;object-fit:cover}'
 +'body.domvibePreview{background:#050405}body.domvibePreview:before{content:"";position:fixed;inset:0;z-index:-2;background:linear-gradient(90deg,#0006,transparent 18%,#000b 38%,#000d 50%,#000b 62%,transparent 82%,#0006),linear-gradient(#000a,transparent 25%,transparent 58%,#000e),radial-gradient(circle at 8% 48%,#d9041640,transparent 36%),radial-gradient(circle at 94% 42%,#f5c54236,transparent 36%),url("brand/domvibe-fond.svg") center 34%/cover no-repeat}'
 +'body.domvibePreview main{position:relative;z-index:1}body.domvibePreview h1{color:#fff;text-shadow:0 4px 24px #000}body.domvibePreview h1 span{color:#f5c542;text-shadow:0 0 24px #f5c54299}body.domvibePreview .slogan{color:#fff;font-weight:800;text-shadow:0 2px 12px #000}'
 +'body.domvibePreview .card{background:linear-gradient(160deg,#160608e8,#08080bd9);border-color:#f5c54288;box-shadow:0 22px 55px #000d;backdrop-filter:blur(10px)}body.domvibePreview #appNav{background:#0b0708e6;border-color:#f5c54288}'
 +'body.domvibePreview:after{content:"";position:fixed;left:0;right:0;bottom:0;height:24vh;z-index:-1;pointer-events:none;background:url("brand/flammes.svg") center bottom/cover no-repeat;opacity:.5;filter:saturate(1.2);-webkit-mask-image:linear-gradient(transparent,#000 55%);mask-image:linear-gradient(transparent,#000 55%)}'
 +'.domvibeDecor{position:fixed;inset:0;z-index:0;pointer-events:none;overflow:hidden}.domvibeDecor svg{position:absolute;left:50%;transform:translateX(-50%);width:min(560px,110vw);height:150px;filter:drop-shadow(0 2px 5px #000)}.domvibeDecor .chainsTop{top:-18px}.domvibeDecor .chainsBottom{bottom:-34px;transform:translateX(-50%) rotate(180deg)}.domvibeCrown{display:block;width:92px;height:62px;margin:0 auto -4px;filter:drop-shadow(0 0 14px #f5c54288)}'
 +'body.prideTheme .card{border-image:linear-gradient(90deg,#e40303,#ff8c00,#ffed00,#008026,#244ee0,#732982) 1}';
 document.head.appendChild(style);

 var card=document.createElement('section');
 card.id='communityCard';card.className='card hidden';card.setAttribute('data-no-i18n','');card.setAttribute('data-nosnippet','');
 card.innerHTML='<h2>'+tr('community')+'</h2><div class="prideBar" aria-hidden="true"></div>'
 +'<div class="commTabs" role="tablist">'
 +['map','feed','groups','calls','intl','live'].map(function(k,i){
   return '<button type="button" data-comm-tab="'+k+'"'+(i===0?' class="active"':'')+'>'+tr(k)+'</button>';}).join('')
 +'</div><div id="commMsg" class="msg"></div><div id="commBody"></div>';
 var admin=el('adminCard');
 if(admin&&admin.parentNode)admin.parentNode.insertBefore(card,admin);
 else document.querySelector('main').appendChild(card);

 var nav=el('appNav');
 if(nav&&!el('communityNavButton')){
  var b=document.createElement('button');b.type='button';b.id='communityNavButton';
  b.textContent=tr('community');b.setAttribute('data-no-i18n','');
  var profileBtn=nav.querySelector('[data-view="profile"]');
  if(profileBtn)nav.insertBefore(b,profileBtn);else nav.appendChild(b);
  b.onclick=function(){showCommunity();};
  nav.querySelectorAll('button[data-view]').forEach(function(x){
   x.addEventListener('click',function(){card.classList.add('hidden');});});
 }
 card.querySelectorAll('[data-comm-tab]').forEach(function(b){
  b.onclick=function(){
   card.querySelectorAll('[data-comm-tab]').forEach(function(x){x.classList.toggle('active',x===b);});
   renderTab(b.dataset.commTab);};});
 buildAdminSections();
 brandPreview();
}
var commOpen=false;
function showCommunity(){
 commOpen=true;
 ['discoveryCard','matchesCard','messagesCard','profileCard','adminCard'].forEach(function(id){
  var n=el(id);if(n)n.classList.add('hidden');});
 el('communityCard').classList.remove('hidden');
 document.querySelectorAll('#appNav button').forEach(function(x){x.classList.remove('active');});
 var nb=el('communityNavButton');if(nb){nb.classList.add('active');nb.scrollIntoView({behavior:'smooth',block:'nearest',inline:'center'});}
 var active=document.querySelector('[data-comm-tab].active');
 renderTab(active?active.dataset.commTab:'map');
 window.scrollTo({top:0,behavior:'smooth'});
}
function approved(){return !!(window.currentProfile||(typeof currentProfile!=='undefined'&&currentProfile))&&currentProfile&&currentProfile.status==='approved';}
function renderTab(tab){
 var body=el('commBody');if(!body)return;
 msg('commMsg','',true);el('commMsg').className='msg';
 if(!approved()){body.innerHTML='<div class="lockedBox">'+esc(tr('needApproved'))+'</div>';return;}
 if(tab==='map')renderMap(body);
 else if(tab==='feed')renderFeed(body);
 else if(tab==='groups')renderGroups(body);
 else if(tab==='calls')renderCalls(body);
 else if(tab==='intl')renderIntl(body);
 else renderLive(body);
}

/* ---------- Carte par zones (phase 7) ---------- */
function sectorPos(sector,distKm,radius){
 var ang={N:-90,NE:-45,E:0,SE:45,S:90,SO:135,O:180,NO:-135,ici:0}[sector];
 if(ang===undefined)ang=0;
 var frac=sector==='ici'?0.08:Math.min(0.92,0.18+0.74*(distKm/Math.max(radius,1)));
 var rad=ang*Math.PI/180;
 return {x:50+frac*46*Math.cos(rad),y:50+frac*46*Math.sin(rad)};
}
function distLabel(m){
 if(m.exact_distance_m!==null&&m.exact_distance_m!==undefined){
  var d=Number(m.exact_distance_m);
  return d<1000?d+' m':(d/1000).toFixed(d<10000?1:0)+' km';}
 var km=Number(m.approx_distance_km);
 if(!isFinite(km))return '';
 return tr('approx')+' '+(km<1?'<1':Math.round(km))+' km';
}
function renderMap(body){
 body.innerHTML='<p class="small">'+esc(tr('mapIntro'))+'</p><div id="mapBox"><p class="small">…</p></div>';
 probe(7).then(function(ok){
  var box=el('mapBox');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase7-carte-proches.sql</code></div>';return;}
  rpc('my_map_visibility').then(function(r){
   if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
   box.innerHTML='<label class="check"><input type="checkbox" id="mapOptIn"'+(r.data?' checked':'')+'> '+esc(tr('mapOptIn'))+'</label>'
   +'<label>'+esc(tr('radius'))+' <output id="mapRadiusOut">50 km</output></label>'
   +'<input type="range" id="mapRadius" min="5" max="500" step="5" value="50">'
   +'<button type="button" id="mapSearch">'+esc(tr('search'))+'</button><div id="mapResults"></div>';
   el('mapRadius').oninput=function(){el('mapRadiusOut').textContent=this.value+' km';};
   el('mapOptIn').onchange=function(){
    rpc('set_map_visibility',{p_visible:this.checked}).then(function(x){
     if(x.error)msg('commMsg',errText(x.error),false);
     else{msg('commMsg',tr('saved'),true);if(el('mapOptIn').checked)loadNearby();}});};
   el('mapSearch').onclick=loadNearby;
   if(r.data)loadNearby();
  });});
}
function loadNearby(){
 var radius=Number((el('mapRadius')||{}).value||50);
 var box=el('mapResults');if(!box)return;
 box.innerHTML='<p class="small">…</p>';
 rpc('nearby_members',{p_radius_km:radius,p_age_min:18,p_age_max:99,p_identity_tags:null})
 .then(function(r){
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  var rows=r.data||[];
  return loadPride(rows.map(function(m){return m.profile_id;})).then(function(){
   if(!rows.length){box.innerHTML='<div class="lockedBox">'+esc(tr('noNearby'))+'</div>';return;}
   var dots=rows.slice(0,30).map(function(m){
    var p=sectorPos(m.sector,Number(m.approx_distance_km)||0,radius);
    return '<span class="radarDot" style="left:'+p.x+'%;top:'+p.y+'%">'+esc(m.pseudo)+'</span>';}).join('');
   box.innerHTML='<div class="radar" aria-hidden="true"><span class="radarCenter">📍</span>'+dots+'</div>'
   +rows.map(function(m){
     return '<article class="adminCard"><h3>'+esc(m.pseudo)+', '+Number(m.age)+prideBadgeHtml(m.profile_id)
     +(m.is_premium?' <span class="premiumBadge">⭐ Premium</span>':'')+'</h3>'
     +'<p class="small">📍 '+esc(m.city)+' · '+esc(distLabel(m))+(m.sector&&m.sector!=='ici'?' · '+esc(m.sector):'')
     +((m.identity_tags&&m.identity_tags.length)?' · '+esc(m.identity_tags.join(', ')):'')+'</p>'
     +reportButtons(m.profile_id,m.pseudo)+'</article>';}).join('');
   bindReportButtons(box,loadNearby);
  });});
}

/* ---------- Stories / fil (phase 8) ---------- */
function renderFeed(body){
 body.innerHTML='<p class="small">'+esc(tr('feedIntro'))+'</p><div id="feedBox"><p class="small">…</p></div>';
 probe(8).then(function(ok){
  var box=el('feedBox');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase8-stories-fil.sql</code></div>';return;}
  box.innerHTML='<textarea id="postBody" maxlength="500" rows="3" placeholder="'+esc(tr('writePost'))+'"></textarea>'
  +'<select id="postPhoto"><option value="">'+esc(tr('noPhoto'))+'</option></select>'
  +'<label class="check"><input type="checkbox" id="postStory"> '+esc(tr('asStory'))+'</label>'
  +'<button type="button" id="postPublish">'+esc(tr('publish'))+'</button>'
  +'<h3>'+esc(tr('stories'))+'</h3><div id="storiesBox"></div>'
  +'<div class="sectionHead"><h3>📸 '+esc(tr('feed'))+'</h3><button type="button" class="secondary" id="feedRefresh">'+esc(tr('refresh'))+'</button></div>'
  +'<div id="postsBox"></div><h3>'+esc(tr('myPosts'))+'</h3><div id="myPostsBox"></div>';
  /* Mes photos publiques déjà approuvées seulement */
  client.from('member_media').select('id,storage_path')
   .eq('owner_id',currentUser.id).eq('media_type','photo')
   .eq('visibility','public').eq('status','approved')
   .then(function(r){var sel=el('postPhoto');if(!sel||r.error)return;
    (r.data||[]).forEach(function(m,i){var o=document.createElement('option');
     o.value=m.id;o.textContent='📸 '+(i+1);sel.appendChild(o);});});
  el('postPublish').onclick=function(){
   var kind=el('postStory').checked?'story':'post';
   rpc('create_social_post',{p_kind:kind,p_body:el('postBody').value,
    p_media_id:el('postPhoto').value||null}).then(function(r){
    if(r.error){msg('commMsg',errText(r.error),false);return;}
    el('postBody').value='';msg('commMsg',tr('pending')+' ✓',true);loadMyPosts();});};
  el('feedRefresh').onclick=loadFeed;
  loadFeed();loadMyPosts();
 });}
function postCard(p){
 return '<article class="adminCard" data-post="'+esc(p.post_id)+'">'
 +(p.photo_path?'<img class="candidatePhoto" data-photo="'+esc(p.photo_path)+'" alt="">':'')
 +'<h3>'+esc(p.pseudo)+', '+Number(p.age)+prideBadgeHtml(p.author_id)
 +(p.is_premium?' <span class="premiumBadge">⭐ Premium</span>':'')+'</h3>'
 +'<p class="small">📍 '+esc(p.city)+' · '+esc(new Date(p.created_at).toLocaleString(lang()))+'</p>'
 +(p.body?'<p class="bio">'+esc(p.body)+'</p>':'')
 +'<div class="commActions"><button type="button" class="secondary" data-like="'+esc(p.post_id)+'">'
 +(p.liked_by_me?'❤️':'🤍')+' '+Number(p.like_count||0)+'</button>'
 +'<button type="button" class="secondary" data-comments="'+esc(p.post_id)+'">💬 '+Number(p.comment_count||0)+'</button></div>'
 +'<div data-comments-box="'+esc(p.post_id)+'"></div>'
 +reportButtons(p.author_id,p.pseudo)
 +'<div class="commActions"><button type="button" class="dangerGhost" data-report-post="'+esc(p.post_id)+'" data-author="'+esc(p.author_id)+'" data-pseudo="'+esc(p.pseudo)+'">'+tr('report')+' 📸</button>'
 +'<button type="button" class="dangerGhost" data-escort-post="'+esc(p.post_id)+'" data-author="'+esc(p.author_id)+'" data-pseudo="'+esc(p.pseudo)+'">'+tr('reportEscort')+'</button></div>'
 +'</article>';
}
function hydratePhotos(root){
 root.querySelectorAll('img[data-photo]').forEach(function(img){
  if(typeof signedPhotoUrl==='function')
   signedPhotoUrl(img.dataset.photo).then(function(u){if(u)img.src=u;else img.remove();});});
}
function loadFeed(){
 var sb=el('storiesBox'),pb=el('postsBox');if(!pb)return;
 Promise.all([rpc('list_social_feed',{p_kind:'story',p_limit:30}),
              rpc('list_social_feed',{p_kind:'post',p_limit:30})]).then(function(res){
  var stories=res[0],posts=res[1];
  if(posts.error){pb.innerHTML='<div class="lockedBox">'+esc(errText(posts.error))+'</div>';return;}
  var all=(stories.data||[]).concat(posts.data||[]);
  return loadPride(all.map(function(p){return p.author_id;})).then(function(){
   if(sb)sb.innerHTML=(stories.data&&stories.data.length)
    ?'<div class="storyRow">'+stories.data.map(function(p){
      return '<div class="storyBubble">'
      +(p.photo_path?'<img data-photo="'+esc(p.photo_path)+'" alt="">':'<div class="candidateAvatar">📸</div>')
      +'<div class="small"><strong>'+esc(p.pseudo)+'</strong>'+prideBadgeHtml(p.author_id)+'</div>'
      +(p.body?'<div class="small">'+esc(p.body)+'</div>':'')+'</div>';}).join('')+'</div>'
    :'<p class="small">'+esc(tr('emptyFeed'))+'</p>';
   pb.innerHTML=(posts.data&&posts.data.length)?posts.data.map(postCard).join('')
    :'<div class="lockedBox">'+esc(tr('emptyFeed'))+'</div>';
   hydratePhotos(el('feedBox'));
   bindReportButtons(pb,loadFeed);
   pb.querySelectorAll('[data-like]').forEach(function(b){b.onclick=function(){
    rpc('toggle_social_like',{p_post_id:b.dataset.like}).then(function(r){
     if(r.error)msg('commMsg',errText(r.error),false);else loadFeed();});};});
   pb.querySelectorAll('[data-comments]').forEach(function(b){b.onclick=function(){
    toggleComments(b.dataset.comments);};});
   pb.querySelectorAll('[data-report-post]').forEach(function(b){b.onclick=function(){
    reportContent(b.dataset.reportPost,null,'autre');};});
   pb.querySelectorAll('[data-escort-post]').forEach(function(b){b.onclick=function(){
    reportContent(b.dataset.escortPost,null,'prostitution-escorte',b);};});
  });});
}
function reportContent(postId,commentId,reason,btn){
 rpc('report_social_content',{p_post_id:postId,p_comment_id:commentId,
  p_reason:reason,p_detail:''}).then(function(r){
  if(r.error){msg('commMsg',errText(r.error),false);return;}
  msg('commMsg',tr('done'),true);
  /* Escorte : enchaîner le signalement membre existant (sourdine immédiate) */
  if(reason==='prostitution-escorte'&&btn&&typeof openReport==='function')
   openReport({profile_id:btn.dataset.author,pseudo:btn.dataset.pseudo},'commMsg','prostitution-escorte');
  loadFeed();});}
function toggleComments(postId){
 var box=document.querySelector('[data-comments-box="'+postId+'"]');if(!box)return;
 if(box.innerHTML){box.innerHTML='';return;}
 box.innerHTML='<p class="small">…</p>';
 rpc('list_social_comments',{p_post_id:postId}).then(function(r){
  if(r.error){box.innerHTML='<p class="small">'+esc(errText(r.error))+'</p>';return;}
  box.innerHTML=(r.data||[]).map(function(c){
   return '<p class="small"><strong>'+esc(c.pseudo)+'</strong> · '+esc(c.body)
   +' <button type="button" class="dangerGhost" data-report-comment="'+esc(c.comment_id)+'" data-author="'+esc(c.author_id)+'" data-pseudo="'+esc(c.pseudo)+'">🚨</button></p>';}).join('')
  +'<textarea maxlength="300" rows="2" placeholder="'+esc(tr('comment'))+'" data-comment-input="'+esc(postId)+'"></textarea>'
  +'<button type="button" class="secondary" data-comment-send="'+esc(postId)+'">'+esc(tr('send'))+'</button>';
  box.querySelectorAll('[data-report-comment]').forEach(function(b){b.onclick=function(){
   reportContent(null,b.dataset.reportComment,'autre');};});
  var send=box.querySelector('[data-comment-send]');
  send.onclick=function(){
   var input=box.querySelector('[data-comment-input]');
   rpc('create_social_comment',{p_post_id:postId,p_body:input.value}).then(function(x){
    if(x.error)msg('commMsg',errText(x.error),false);
    else{msg('commMsg',tr('pending')+' ✓',true);box.innerHTML='';}});};
 });}
function loadMyPosts(){
 var box=el('myPostsBox');if(!box)return;
 rpc('my_social_posts').then(function(r){
  if(r.error){box.innerHTML='';return;}
  box.innerHTML=(r.data||[]).map(function(p){
   return '<p class="small">'+(p.kind==='story'?'📸':'📝')+' '+esc(p.body||'')
   +' — <strong>'+esc(p.post_status)+'</strong>'
   +' <button type="button" class="dangerGhost" data-del-post="'+esc(p.post_id)+'">🗑️</button></p>';}).join('')
   ||'<p class="small">'+esc(tr('emptyFeed'))+'</p>';
  box.querySelectorAll('[data-del-post]').forEach(function(b){b.onclick=function(){
   rpc('delete_my_social_post',{p_post_id:b.dataset.delPost}).then(function(){loadMyPosts();loadFeed();});};});
 });}

/* ---------- Groupes (phase 9) ---------- */
var openGroupId=null;
function renderGroups(body){
 body.innerHTML='<p class="small">'+esc(tr('groupsIntro'))+'</p><div id="groupsBox"><p class="small">…</p></div>';
 probe(9).then(function(ok){
  var box=el('groupsBox');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase9-groupes.sql</code></div>';return;}
  box.innerHTML='<h3>'+esc(tr('proposeGroup'))+'</h3>'
  +'<input id="groupName" maxlength="60" placeholder="'+esc(tr('groupName'))+'">'
  +'<textarea id="groupDesc" maxlength="500" rows="2" placeholder="'+esc(tr('groupDesc'))+'"></textarea>'
  +'<select id="groupTheme"><option value="general">Général</option><option value="rencontres">Rencontres</option>'
  +'<option value="fantasmes">Fantasmes</option><option value="lgbtq">🌈 LGBTQ+</option>'
  +'<option value="ville">Ville</option><option value="premium">⭐ Premium</option><option value="autre">Autre</option></select>'
  +'<button type="button" id="groupPropose">'+esc(tr('proposeGroup'))+'</button>'
  +'<div class="sectionHead"><h3>'+esc(tr('groups'))+'</h3><button type="button" class="secondary" id="groupsRefresh">'+esc(tr('refresh'))+'</button></div>'
  +'<div id="groupsList"></div><div id="groupThread"></div>';
  el('groupPropose').onclick=function(){
   rpc('propose_group',{p_name:el('groupName').value,p_description:el('groupDesc').value,
    p_theme:el('groupTheme').value}).then(function(r){
    if(r.error)msg('commMsg',errText(r.error),false);
    else{msg('commMsg',tr('pending')+' ✓',true);el('groupName').value='';el('groupDesc').value='';}});};
  el('groupsRefresh').onclick=loadGroups;
  loadGroups();
 });}
function loadGroups(){
 var box=el('groupsList');if(!box)return;
 rpc('list_groups').then(function(r){
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  box.innerHTML=(r.data||[]).map(function(g){
   return '<article class="adminCard"><h3>'+(g.theme==='lgbtq'?'🌈 ':'👥 ')+esc(g.name)+'</h3>'
   +(g.description?'<p class="bio">'+esc(g.description)+'</p>':'')
   +'<p class="small">'+Number(g.member_count)+' '+esc(tr('members'))
   +(g.my_role?' · '+esc(g.my_role):'')+'</p>'
   +'<div class="commActions">'
   +(g.is_member
     ?'<button type="button" data-open-group="'+esc(g.group_id)+'" data-name="'+esc(g.name)+'" data-role="'+esc(g.my_role||'')+'">💬 '+esc(g.name)+'</button>'
      +(g.my_role!=='owner'?'<button type="button" class="secondary" data-leave-group="'+esc(g.group_id)+'">'+esc(tr('leave'))+'</button>':'')
     :'<button type="button" data-join-group="'+esc(g.group_id)+'">'+esc(tr('join'))+'</button>')
   +'<button type="button" class="dangerGhost" data-report-group="'+esc(g.group_id)+'">'+tr('report')+'</button>'
   +'</div></article>';}).join('')
   ||'<div class="lockedBox">'+esc(tr('emptyFeed'))+'</div>';
  box.querySelectorAll('[data-join-group]').forEach(function(b){b.onclick=function(){
   rpc('join_group',{p_group_id:b.dataset.joinGroup}).then(function(x){
    if(x.error)msg('commMsg',errText(x.error),false);else loadGroups();});};});
  box.querySelectorAll('[data-leave-group]').forEach(function(b){b.onclick=function(){
   rpc('leave_group',{p_group_id:b.dataset.leaveGroup}).then(function(){openGroupId=null;el('groupThread').innerHTML='';loadGroups();});};});
  box.querySelectorAll('[data-open-group]').forEach(function(b){b.onclick=function(){
   openGroup(b.dataset.openGroup,b.dataset.name,b.dataset.role);};});
  box.querySelectorAll('[data-report-group]').forEach(function(b){b.onclick=function(){
   rpc('report_group_content',{p_group_id:b.dataset.reportGroup,p_message_id:null,
    p_reason:'autre',p_detail:''}).then(function(x){
    msg('commMsg',x.error?errText(x.error):tr('done'),!x.error);});};});
 });}
function openGroup(groupId,name,myRole){
 openGroupId=groupId;
 var box=el('groupThread');if(!box)return;
 box.innerHTML='<h3>💬 '+esc(name)+'</h3><div id="groupMessages"><p class="small">…</p></div>'
 +'<textarea id="groupInput" maxlength="500" rows="2" placeholder="'+esc(tr('writeGroup'))+'"></textarea>'
 +'<button type="button" id="groupSend">'+esc(tr('send'))+'</button>';
 el('groupSend').onclick=function(){
  rpc('send_group_message',{p_group_id:groupId,p_body:el('groupInput').value}).then(function(r){
   if(r.error)msg('commMsg',errText(r.error),false);
   else{el('groupInput').value='';msg('commMsg',tr('pending')+' ✓',true);loadGroupMessages(groupId,myRole);}});};
 loadGroupMessages(groupId,myRole);
 box.scrollIntoView({behavior:'smooth'});
}
function loadGroupMessages(groupId,myRole){
 var box=el('groupMessages');if(!box)return;
 rpc('list_group_messages',{p_group_id:groupId,p_limit:50}).then(function(r){
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  var canReview=(myRole==='owner'||myRole==='moderator'
   ||(typeof isTeamMember==='function'&&isTeamMember()));
  box.innerHTML=(r.data||[]).slice().reverse().map(function(m){
   return '<article class="adminCard"><p class="small"><strong>'+esc(m.pseudo)+'</strong> · '
   +esc(new Date(m.created_at).toLocaleString(lang()))
   +(m.message_status!=='approved'?' · <strong>'+esc(m.message_status)+'</strong>':'')+'</p>'
   +'<p class="bio">'+esc(m.body)+'</p>'
   +(canReview&&m.message_status!=='approved'
     ?'<div class="commActions"><button type="button" data-review-gmsg="'+esc(m.message_id)+'" data-decision="approved">'+esc(tr('approve'))+'</button>'
      +'<button type="button" class="dangerGhost" data-review-gmsg="'+esc(m.message_id)+'" data-decision="rejected">'+esc(tr('reject'))+'</button></div>':'')
   +'<div class="commActions"><button type="button" class="dangerGhost" data-report-gmsg="'+esc(m.message_id)+'" data-author="'+esc(m.author_id)+'" data-pseudo="'+esc(m.pseudo)+'">'+tr('report')+'</button>'
   +'<button type="button" class="dangerGhost" data-escort-gmsg="'+esc(m.message_id)+'" data-author="'+esc(m.author_id)+'" data-pseudo="'+esc(m.pseudo)+'">'+tr('reportEscort')+'</button></div>'
   +'</article>';}).join('')
   ||'<p class="small">'+esc(tr('emptyFeed'))+'</p>';
  box.querySelectorAll('[data-review-gmsg]').forEach(function(b){b.onclick=function(){
   rpc('review_group_message',{p_message_id:b.dataset.reviewGmsg,
    p_decision:b.dataset.decision,p_note:''}).then(function(x){
    if(x.error)msg('commMsg',errText(x.error),false);
    else loadGroupMessages(groupId,myRole);});};});
  function rep(attr,reason){box.querySelectorAll('['+attr+']').forEach(function(b){
   b.onclick=function(){
    rpc('report_group_content',{p_group_id:null,
     p_message_id:b.getAttribute(attr),p_reason:reason,p_detail:''}).then(function(x){
     if(x.error){msg('commMsg',errText(x.error),false);return;}
     msg('commMsg',tr('done'),true);
     if(reason==='prostitution-escorte'&&typeof openReport==='function')
      openReport({profile_id:b.dataset.author,pseudo:b.dataset.pseudo},'commMsg','prostitution-escorte');
     loadGroupMessages(groupId,myRole);});};});}
  rep('data-report-gmsg','autre');rep('data-escort-gmsg','prostitution-escorte');
 });}

/* ---------- Appels caméra VIP/Premium (phase 10, WebRTC) ---------- */
var callState={id:null,pc:null,local:null,remoteId:null,remotePseudo:'',isCaller:false,
 lastSignal:0,pollTimer:null,signalTimer:null,offerSent:false,answerSent:false,pendingIce:[]};
function renderCalls(body){
 body.innerHTML='<p class="small">'+esc(tr('callsIntro'))+'</p><div id="callsBox"><p class="small">…</p></div>'
 +'<div id="callStage"></div>';
 probe(10).then(function(ok){
  var box=el('callsBox');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase10-appels-video.sql</code></div>';return;}
  rpc('list_matches').then(function(r){
   if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
   var rows=r.data||[];
   box.innerHTML=rows.length?rows.map(function(m){
    return '<article class="adminCard"><h3>❤️ '+esc(m.pseudo)+', '+Number(m.age)
    +(m.is_premium?' <span class="premiumBadge">⭐ Premium</span>':'')+'</h3>'
    +'<div class="commActions"><button type="button" data-call="'+esc(m.profile_id)+'" data-pseudo="'+esc(m.pseudo)+'">'+esc(tr('callBtn'))+'</button></div>'
    +reportButtons(m.profile_id,m.pseudo)+'</article>';}).join('')
    :'<div class="lockedBox">'+esc(tr('noMatch'))+'</div>';
   bindReportButtons(box,function(){renderTab('calls');});
   box.querySelectorAll('[data-call]').forEach(function(b){b.onclick=function(){
    startCall(b.dataset.call,b.dataset.pseudo);};});
  });});}
function callStageHtml(title){
 return '<article class="adminCard"><h3>'+esc(title)+'</h3>'
 +'<div class="callVideos"><video id="remoteVideo" autoplay playsinline></video>'
 +'<video id="localVideo" autoplay playsinline muted></video></div>'
 +'<div class="commActions"><button type="button" class="secondary" id="toggleMic">🎤 '+esc(tr('mute'))+'</button>'
 +'<button type="button" class="secondary" id="toggleCam">📷 '+esc(tr('camera'))+'</button>'
 +'<button type="button" class="dangerGhost" id="hangupBtn">📞 '+esc(tr('hangup'))+'</button></div>'
 +reportButtons(callState.remoteId,callState.remotePseudo)+'</article>';
}
function bindCallStage(){
 var stage=el('callStage');if(!stage)return;
 bindReportButtons(stage,function(){hangup();});
 var h=el('hangupBtn');if(h)h.onclick=function(){hangup();};
 var mic=el('toggleMic');if(mic)mic.onclick=function(){
  if(!callState.local)return;
  callState.local.getAudioTracks().forEach(function(t){t.enabled=!t.enabled;});
  mic.textContent=(callState.local.getAudioTracks()[0]&&callState.local.getAudioTracks()[0].enabled?'🎤 ':'🔇 ')+tr('mute');};
 var cam=el('toggleCam');if(cam)cam.onclick=function(){
  if(!callState.local)return;
  callState.local.getVideoTracks().forEach(function(t){t.enabled=!t.enabled;});
  cam.textContent=(callState.local.getVideoTracks()[0]&&callState.local.getVideoTracks()[0].enabled?'📷 ':'🚫📷 ')+tr('camera');};
}
function getMedia(){
 return navigator.mediaDevices.getUserMedia({video:true,audio:true});
}
function newPeer(){
 /* STUN public seulement; aucun TURN configuré (limite affichée). */
 var pc=new RTCPeerConnection({iceServers:[{urls:'stun:stun.l.google.com:19302'}]});
 pc.onicecandidate=function(e){
  if(e.candidate&&callState.id)
   rpc('send_call_signal',{p_call_id:callState.id,p_kind:'ice',
    p_payload:e.candidate.toJSON?e.candidate.toJSON():e.candidate});};
 pc.ontrack=function(e){
  var v=el('remoteVideo');if(v&&e.streams&&e.streams[0])v.srcObject=e.streams[0];};
 pc.onconnectionstatechange=function(){
  if(['failed','disconnected','closed'].indexOf(pc.connectionState)>=0)
   msg('commMsg',tr('error')+' : WebRTC '+pc.connectionState,false);};
 return pc;
}
function attachLocal(stream){
 callState.local=stream;
 var v=el('localVideo');if(v)v.srcObject=stream;
 stream.getTracks().forEach(function(t){callState.pc.addTrack(t,stream);});
}
function startCall(calleeId,pseudo){
 if(callState.id){msg('commMsg',tr('calling'),false);return;}
 rpc('start_video_call',{p_callee_id:calleeId}).then(function(r){
  if(r.error){msg('commMsg',errText(r.error),false);return;}
  var row=(r.data||[])[0];if(!row)return;
  callState.id=row.call_id;callState.isCaller=true;
  callState.remoteId=calleeId;callState.remotePseudo=pseudo;
  callState.lastSignal=0;callState.offerSent=false;callState.answerSent=false;
  var stage=el('callStage');if(stage)stage.innerHTML=callStageHtml(tr('calling')+' '+pseudo);
  bindCallStage();
  callState.pc=newPeer();
  getMedia().then(function(stream){
   attachLocal(stream);
   return callState.pc.createOffer();
  }).then(function(offer){
   return callState.pc.setLocalDescription(offer).then(function(){
    return rpc('send_call_signal',{p_call_id:callState.id,p_kind:'offer',
     p_payload:{type:offer.type,sdp:offer.sdp}});});
  }).then(function(){callState.offerSent=true;startSignalPolling();})
  .catch(function(e){msg('commMsg',tr('error')+' : '+(e&&e.message||e),false);hangup();});
 });}
function acceptCall(call){
 callState.id=call.call_id;callState.isCaller=false;
 callState.remoteId=call.caller_id;callState.remotePseudo=call.caller_pseudo;
 callState.lastSignal=0;callState.offerSent=false;callState.answerSent=false;
 hideIncoming();
 rpc('respond_video_call',{p_call_id:call.call_id,p_accept:true}).then(function(r){
  if(r.error){msg('commMsg',errText(r.error),false);resetCall();return;}
  if(!commOpen)showCommunity();
  var tab=document.querySelector('[data-comm-tab="calls"]');if(tab)tab.click();
  setTimeout(function(){
   var stage=el('callStage');
   if(stage)stage.innerHTML=callStageHtml('📹 '+call.caller_pseudo);
   bindCallStage();
   callState.pc=newPeer();
   getMedia().then(function(stream){attachLocal(stream);startSignalPolling();})
   .catch(function(e){msg('commMsg',tr('error')+' : '+(e&&e.message||e),false);hangup();});
  },300);
 });}
function startSignalPolling(){
 stopSignalPolling();
 callState.signalTimer=setInterval(pollSignals,1500);pollSignals();
}
function stopSignalPolling(){
 if(callState.signalTimer)clearInterval(callState.signalTimer);
 callState.signalTimer=null;
}
function pollSignals(){
 if(!callState.id)return;
 rpc('poll_call_signals',{p_call_id:callState.id,p_after_id:callState.lastSignal})
 .then(function(r){
  if(r.error||!callState.pc)return;
  var chain=Promise.resolve();
  (r.data||[]).forEach(function(sig){
   callState.lastSignal=Math.max(callState.lastSignal,Number(sig.signal_id));
   chain=chain.then(function(){return handleSignal(sig);});});
  return chain;
 }).catch(function(){});
}
function handleSignal(sig){
 var pc=callState.pc;if(!pc)return Promise.resolve();
 if(sig.kind==='offer'&&!callState.isCaller){
  return pc.setRemoteDescription(new RTCSessionDescription(sig.payload))
  .then(function(){return pc.createAnswer();})
  .then(function(answer){return pc.setLocalDescription(answer).then(function(){
   return rpc('send_call_signal',{p_call_id:callState.id,p_kind:'answer',
    p_payload:{type:answer.type,sdp:answer.sdp}});});})
  .then(function(){callState.answerSent=true;flushIce();})
  .catch(function(e){msg('commMsg',tr('error')+' : '+(e&&e.message||e),false);});
 }
 if(sig.kind==='answer'&&callState.isCaller){
  return pc.setRemoteDescription(new RTCSessionDescription(sig.payload))
  .then(function(){flushIce();})
  .catch(function(e){msg('commMsg',tr('error')+' : '+(e&&e.message||e),false);});
 }
 if(sig.kind==='ice'){
  if(pc.remoteDescription)
   return pc.addIceCandidate(new RTCIceCandidate(sig.payload)).catch(function(){});
  callState.pendingIce.push(sig.payload);
 }
 return Promise.resolve();
}
function flushIce(){
 var pc=callState.pc;if(!pc)return;
 callState.pendingIce.splice(0).forEach(function(c){
  pc.addIceCandidate(new RTCIceCandidate(c)).catch(function(){});});
}
function resetCall(){
 stopSignalPolling();
 if(callState.pc){try{callState.pc.close();}catch(e){}}
 if(callState.local)callState.local.getTracks().forEach(function(t){t.stop();});
 callState={id:null,pc:null,local:null,remoteId:null,remotePseudo:'',isCaller:false,
  lastSignal:0,pollTimer:callState.pollTimer,signalTimer:null,
  offerSent:false,answerSent:false,pendingIce:[]};
 var stage=el('callStage');if(stage)stage.innerHTML='';
}
function hangup(){
 var id=callState.id;
 if(id)rpc('end_video_call',{p_call_id:id});
 resetCall();msg('commMsg',tr('done'),true);
}
/* Sonnerie entrante : polling léger quand connecté et approuvé */
var incomingShownFor=null;
function hideIncoming(){var n=el('incomingCall');if(n)n.remove();incomingShownFor=null;}
function showIncoming(call){
 if(incomingShownFor===call.call_id||callState.id)return;
 incomingShownFor=call.call_id;hideIncoming();incomingShownFor=call.call_id;
 var box=document.createElement('div');box.id='incomingCall';box.setAttribute('data-no-i18n','');
 box.style.cssText='position:fixed;left:50%;transform:translateX(-50%);bottom:calc(96px + env(safe-area-inset-bottom));z-index:60;width:min(420px,calc(100% - 24px));background:#1d1d21;border:2px solid #ff2a2a;border-radius:18px;padding:16px;color:#fff;box-shadow:0 14px 38px #000c';
 box.innerHTML='<strong>'+esc(tr('incoming'))+' '+esc(call.caller_pseudo)+'</strong>'
 +'<p class="small">⭐ Premium/VIP · '+esc(tr('callsIntro'))+'</p>'
 +'<div class="commActions"><button type="button" id="acceptCallBtn">📹 '+esc(tr('accept'))+'</button>'
 +'<button type="button" class="dangerGhost" id="declineCallBtn">'+esc(tr('decline'))+'</button></div>';
 document.body.appendChild(box);
 el('acceptCallBtn').onclick=function(){acceptCall(call);};
 el('declineCallBtn').onclick=function(){
  rpc('respond_video_call',{p_call_id:call.call_id,p_accept:false});
  hideIncoming();};
}
function pollIncoming(){
 if(!approved()||callState.id)return;
 probe(10).then(function(ok){
  if(!ok)return;
  rpc('poll_video_calls').then(function(r){
   if(r.error)return;
   var rows=r.data||[];
   var incoming=rows.filter(function(c){return !c.i_am_caller&&c.call_status==='ringing';})[0];
   if(incoming)showIncoming(incoming);
   else if(incomingShownFor)hideIncoming();
   /* L'autre a raccroché/refusé pendant mon appel */
   if(callState.id){
    var mine=rows.filter(function(c){return c.call_id===callState.id;})[0];
    if(mine&&['declined','ended','expired','cancelled'].indexOf(mine.call_status)>=0)
     resetCall();
   }
  });});
}

/* ---------- International / Pride (phase 11) + DomVibe aperçu ---------- */
function premiumDisplay(currency){
 var rate=RATES[currency]||1;
 var amount=14.99*rate;
 try{return new Intl.NumberFormat(lang(),{style:'currency',currency:currency,
  maximumFractionDigits:(currency==='JPY'||currency==='KRW')?0:2}).format(amount);}
 catch(e){return amount.toFixed(2)+' '+currency;}
}
function renderIntl(body){
 body.innerHTML='<div class="prideBar" aria-hidden="true"></div>'
 +'<p class="small">'+esc(tr('intlIntro'))+'</p><div id="intlBox"><p class="small">…</p></div>'
 +'<div class="lockedBox"><strong>👑 DomVibe</strong><br>'
 +'<a href="brand/apercu.html">DomVibe — identité / brand</a>'
 +'</div>';
 probe(11).then(function(ok){
  var box=el('intlBox');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase11-international-pride.sql</code></div>';return;}
  rpc('my_preferences').then(function(r){
   if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
   var p=(r.data||[])[0]||{};
   var tz=p.timezone||(Intl.DateTimeFormat().resolvedOptions().timeZone||'');
   var zones=[];try{zones=Intl.supportedValuesOf('timeZone');}catch(e){zones=[tz];}
   box.innerHTML=
    '<label>'+esc(tr('country'))+'</label><input id="prefCountry" maxlength="2" value="'+esc(p.country_code||'')+'" placeholder="CA">'
   +'<label>'+esc(tr('cityDisplay'))+'</label><input id="prefCity" maxlength="60" value="'+esc(p.city_display||'')+'">'
   +'<label>'+esc(tr('timezone'))+'</label><select id="prefTz">'
   +zones.map(function(z){return '<option'+(z===tz?' selected':'')+'>'+esc(z)+'</option>';}).join('')+'</select>'
   +'<p class="small" id="prefClock"></p>'
   +'<label>'+esc(tr('currency'))+'</label><select id="prefCurrency">'
   +Object.keys(RATES).map(function(c){
     return '<option value="'+c+'"'+(c===(p.currency||'CAD')?' selected':'')+'>'+c+' — ≈ '+esc(premiumDisplay(c))+'</option>';}).join('')
   +'</select><p class="small">⭐ Premium : <strong id="prefPrice"></strong> / '
   +'14,99 $ CAD · conversion indicative (référence 2026-12-29), paiement non branché.</p>'
   +'<label class="check"><input type="checkbox" id="prefPride"'+(p.pride_badge?' checked':'')+'> '+esc(tr('prideBadge'))+'</label>'
   +'<select id="prefPrideTheme">'
   +[['rainbow','🌈 Rainbow'],['bi','💗💜💙 Bi'],['trans','🩵🩷🤍 Trans'],['queer','💜🤍💚 Queer']]
     .map(function(x){return '<option value="'+x[0]+'"'+(x[0]===p.pride_theme?' selected':'')+'>'+x[1]+'</option>';}).join('')
   +'</select>'
   +'<button type="button" id="prefSave">'+esc(tr('save'))+'</button>';
   function clock(){
    var n=el('prefClock');if(!n)return;
    try{n.textContent='🕐 '+new Date().toLocaleString(lang(),{timeZone:el('prefTz').value});}
    catch(e){n.textContent='';}}
   function price(){var n=el('prefPrice');if(n)n.textContent='≈ '+premiumDisplay(el('prefCurrency').value);}
   el('prefTz').onchange=clock;el('prefCurrency').onchange=price;clock();price();
   if(p.pride_badge)document.body.classList.add('prideTheme');
   el('prefSave').onclick=function(){
    rpc('set_my_preferences',{
     p_country_code:el('prefCountry').value||null,
     p_city_display:el('prefCity').value||null,
     p_timezone:el('prefTz').value||null,
     p_currency:el('prefCurrency').value,
     p_pride_badge:el('prefPride').checked,
     p_pride_theme:el('prefPride').checked?el('prefPrideTheme').value:'none'
    }).then(function(x){
     if(x.error)msg('commMsg',errText(x.error),false);
     else{msg('commMsg',tr('saved'),true);
      document.body.classList.toggle('prideTheme',el('prefPride').checked);}});};
  });});
}
function renderLive(body){
 body.innerHTML='<p class="small">'+esc(tr('liveIntro'))+'</p>'
 +'<div class="lockedBox">🔴 Live — '+esc(tr('pending'))+'<br>'
 +'<button type="button" disabled>🔴 Live</button></div>'
 +'<p class="small"><a href="docs/live-video-plan.md">Plan technique live / Live technical plan</a></p>';
}
function brandPreview(){
 /* DomVibe = identité principale approuvée par Sylvain (2026-12-29);
    URL actuelle enviessecretes.app conservée, domaine DomVibe non acheté. */
 document.body.classList.add('domvibePreview');
 var decor=document.createElement('div');decor.className='domvibeDecor';decor.setAttribute('aria-hidden','true');
 var chain='<svg class="chainsTop" viewBox="0 0 520 150" preserveAspectRatio="none"><g fill="none" stroke="#f5c542" stroke-width="5" opacity=".82"><path d="M-18 42 C78 104 150 110 226 66"/><path d="M538 42 C442 104 370 110 294 66"/></g><g fill="none" stroke="#ffe29a" stroke-width="4" opacity=".9"><ellipse cx="28" cy="57" rx="17" ry="10" transform="rotate(28 28 57)"/><ellipse cx="72" cy="82" rx="17" ry="10" transform="rotate(18 72 82)"/><ellipse cx="118" cy="95" rx="17" ry="10"/><ellipse cx="166" cy="92" rx="17" ry="10" transform="rotate(-12 166 92)"/><ellipse cx="210" cy="74" rx="17" ry="10" transform="rotate(-25 210 74)"/><ellipse cx="492" cy="57" rx="17" ry="10" transform="rotate(-28 492 57)"/><ellipse cx="448" cy="82" rx="17" ry="10" transform="rotate(-18 448 82)"/><ellipse cx="402" cy="95" rx="17" ry="10"/><ellipse cx="354" cy="92" rx="17" ry="10" transform="rotate(12 354 92)"/><ellipse cx="310" cy="74" rx="17" ry="10" transform="rotate(25 310 74)"/></g></svg>';
 decor.innerHTML=chain+chain.replace('chainsTop','chainsBottom');
 document.body.insertBefore(decor,document.body.firstChild);
 var h=document.querySelector('h1');
 if(h){
  var crown=document.createElement('div');crown.setAttribute('aria-hidden','true');
  crown.innerHTML='<svg class="domvibeCrown" viewBox="0 0 180 120"><defs><linearGradient id="domvibeGold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffe29a"/><stop offset=".5" stop-color="#f5c542"/><stop offset="1" stop-color="#9a6500"/></linearGradient></defs><path d="M22 92 L12 28 L58 62 L90 12 L122 62 L168 28 L158 92 Z" fill="url(#domvibeGold)" stroke="#fff0b3" stroke-width="3" stroke-linejoin="round"/><rect x="20" y="90" width="140" height="16" rx="8" fill="url(#domvibeGold)"/><circle cx="12" cy="22" r="9" fill="#ffe29a"/><circle cx="90" cy="9" r="11" fill="#ffe29a"/><circle cx="168" cy="22" r="9" fill="#ffe29a"/><path d="M90 48 C104 68 106 82 96 92 C92 96 88 96 84 92 C74 82 76 68 90 48Z" fill="#d90416"/></svg>';
  h.parentNode.insertBefore(crown,h);
  h.innerHTML='Dom<span>Vibe</span>';
 }
 var s=document.querySelector('.slogan');
 if(s)s.textContent='Domine la vibe, entre mecs consentants';
 var badges=document.createElement('div');badges.setAttribute('data-no-i18n','');badges.setAttribute('aria-hidden','true');
 badges.style.cssText='position:relative;z-index:1;display:flex;gap:8px;justify-content:center;flex-wrap:wrap;margin:-8px auto 14px;max-width:520px';
 badges.innerHTML=['👑 MAÎTRE','⛓️ SOUMIS','🔥 SWITCH','18+ · CONSENTEMENT'].map(function(t){
  return '<span style="padding:6px 12px;border-radius:99px;background:#0b0708d9;color:#f5c542;border:1px solid #f5c54288;font-size:12px;font-weight:900;letter-spacing:.06em">'+t+'</span>';}).join('');
 var mainEl=document.querySelector('main');
 if(mainEl&&s&&s.parentNode===mainEl)mainEl.insertBefore(badges,s.nextSibling);
 else document.body.insertBefore(badges,document.body.firstChild);
}

/* ---------- Admin : files stories/fil + groupes ---------- */
var adminCommLoaded=false;
function buildAdminSections(){
 var content=el('adminContent');if(!content||el('adminSocial'))return;
 var wrap=document.createElement('div');wrap.setAttribute('data-no-i18n','');
 wrap.innerHTML='<div class="subSection"><h3>📸 Stories / fil / commentaires en attente</h3><div id="adminSocial"></div></div>'
 +'<div class="subSection"><h3>🚨 Signalements fil</h3><div id="adminSocialReports"></div></div>'
 +'<div class="subSection"><h3>👥 Groupes en attente</h3><div id="adminGroups"></div></div>'
 +'<div class="subSection"><h3>🚨 Signalements groupes</h3><div id="adminGroupReports"></div></div>';
 content.appendChild(wrap);
 var refresh=el('refreshAdmin');
 if(refresh)refresh.addEventListener('click',function(){adminCommLoaded=false;loadAdminComm();});
}
function adminErr(box,e,script){
 box.innerHTML='<div class="lockedBox">'+esc(isMissing(e)?tr('notReady'):errText(e))
 +(script?'<br><code>'+esc(script)+'</code>':'')+'</div>';
}
function loadAdminComm(){
 if(typeof isTeamMember!=='function'||!isTeamMember())return;
 /* Stories / fil */
 probe(8).then(function(ok){
  var box=el('adminSocial'),rep=el('adminSocialReports');if(!box)return;
  if(!ok){adminErr(box,{},'supabase/phase8-stories-fil.sql');if(rep)adminErr(rep,{},'');return;}
  rpc('admin_list_pending_social',{p_limit:50}).then(function(r){
   if(r.error){adminErr(box,r.error);return;}
   box.innerHTML=(r.data||[]).map(function(p){
    return '<article class="adminCard"><h3>'+esc(p.kind)+' · '+esc(p.pseudo)+'</h3>'
    +(p.photo_path?'<img class="candidatePhoto" data-photo="'+esc(p.photo_path)+'" alt="">':'')
    +'<p class="bio">'+esc(p.body||'')+'</p>'
    +'<div class="commActions"><button type="button" data-admin-social="'+esc(p.item_id)+'" data-type="'+esc(p.item_type)+'" data-decision="approved">'+esc(tr('approve'))+'</button>'
    +'<button type="button" class="dangerGhost" data-admin-social="'+esc(p.item_id)+'" data-type="'+esc(p.item_type)+'" data-decision="rejected">'+esc(tr('reject'))+'</button>'
    +'<button type="button" class="secondary" data-admin-social="'+esc(p.item_id)+'" data-type="'+esc(p.item_type)+'" data-decision="hidden">🙈</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   hydratePhotos(box);
   box.querySelectorAll('[data-admin-social]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_social',{p_item_id:b.dataset.adminSocial,p_item_type:b.dataset.type,
     p_decision:b.dataset.decision,p_note:''}).then(function(x){
     if(x.error)msg('adminMsg',errText(x.error),false);else loadAdminComm();});};});
  });
  rpc('admin_list_social_reports',{p_limit:50}).then(function(r){
   if(!rep)return;
   if(r.error){adminErr(rep,r.error);return;}
   rep.innerHTML=(r.data||[]).map(function(p){
    return '<article class="adminCard"><h3>🚨 '+esc(p.reason)+' · '+esc(p.author_pseudo)+'</h3>'
    +'<p class="bio">'+esc(p.content_body||'')+'</p>'+(p.detail?'<p class="small">'+esc(p.detail)+'</p>':'')
    +'<div class="commActions"><button type="button" data-admin-srep="'+esc(p.report_id)+'" data-decision="resolved">✅</button>'
    +'<button type="button" class="secondary" data-admin-srep="'+esc(p.report_id)+'" data-decision="dismissed">↩️</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   rep.querySelectorAll('[data-admin-srep]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_social_report',{p_report_id:b.dataset.adminSrep,
     p_decision:b.dataset.decision,p_note:''}).then(function(x){
     if(x.error)msg('adminMsg',errText(x.error),false);else loadAdminComm();});};});
  });
 });
 /* Groupes */
 probe(9).then(function(ok){
  var box=el('adminGroups'),rep=el('adminGroupReports');if(!box)return;
  if(!ok){adminErr(box,{},'supabase/phase9-groupes.sql');if(rep)adminErr(rep,{},'');return;}
  rpc('admin_list_pending_groups',{p_limit:50}).then(function(r){
   if(r.error){adminErr(box,r.error);return;}
   box.innerHTML=(r.data||[]).map(function(g){
    return '<article class="adminCard"><h3>👥 '+esc(g.name)+' · '+esc(g.creator_pseudo)+'</h3>'
    +(g.description?'<p class="bio">'+esc(g.description)+'</p>':'')
    +'<div class="commActions"><button type="button" data-admin-group="'+esc(g.group_id)+'" data-decision="approved">'+esc(tr('approve'))+'</button>'
    +'<button type="button" class="dangerGhost" data-admin-group="'+esc(g.group_id)+'" data-decision="rejected">'+esc(tr('reject'))+'</button>'
    +'<button type="button" class="secondary" data-admin-group="'+esc(g.group_id)+'" data-decision="hidden">🙈</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   box.querySelectorAll('[data-admin-group]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_group',{p_group_id:b.dataset.adminGroup,
     p_decision:b.dataset.decision,p_note:''}).then(function(x){
     if(x.error)msg('adminMsg',errText(x.error),false);else loadAdminComm();});};});
  });
  rpc('admin_list_group_reports',{p_limit:50}).then(function(r){
   if(!rep)return;
   if(r.error){adminErr(rep,r.error);return;}
   rep.innerHTML=(r.data||[]).map(function(p){
    return '<article class="adminCard"><h3>🚨 '+esc(p.reason)+' · '+esc(p.author_pseudo)+'</h3>'
    +'<p class="bio">'+esc(p.content_body||'')+'</p>'+(p.detail?'<p class="small">'+esc(p.detail)+'</p>':'')
    +'<div class="commActions"><button type="button" data-admin-grep="'+esc(p.report_id)+'" data-decision="resolved">✅</button>'
    +'<button type="button" class="secondary" data-admin-grep="'+esc(p.report_id)+'" data-decision="dismissed">↩️</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   rep.querySelectorAll('[data-admin-grep]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_group_report',{p_report_id:b.dataset.adminGrep,
     p_decision:b.dataset.decision,p_note:''}).then(function(x){
     if(x.error)msg('adminMsg',errText(x.error),false);else loadAdminComm();});};});
  });
 });
}

/* ---------- Démarrage ---------- */
function init(){
 buildUI();
 setInterval(function(){
  var loggedIn=!!(typeof currentUser!=='undefined'&&currentUser);
  var nb=el('communityNavButton');
  if(nb)nb.classList.toggle('hidden',!loggedIn);
  if(!loggedIn){var c=el('communityCard');if(c)c.classList.add('hidden');commOpen=false;hideIncoming();}
  var adminCard=el('adminCard');
  if(adminCard&&!adminCard.classList.contains('hidden')&&!adminCommLoaded){
   adminCommLoaded=true;loadAdminComm();}
  if(adminCard&&adminCard.classList.contains('hidden'))adminCommLoaded=false;
 },1500);
 setInterval(pollIncoming,5000);
 setTimeout(pollIncoming,3000);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init);
else init();
})();

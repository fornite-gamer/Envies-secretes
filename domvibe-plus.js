/* DomVibe+ — compatibilité, sécurité, soirées VIP, défis/badges.
   Repli clair tant que phase12-differenciation-domvibe.sql n'est pas
   exécuté. Aucun courriel, aucune adresse exacte publique. */
(function(){
'use strict';
var LANGS=['fr','en','es','pt','de','it','nl','zh','ja','ko','ar','hi'];
function lang(){var l=(window.EnviesI18n&&window.EnviesI18n.lang)||'fr';return LANGS.indexOf(l)>=0?l:'fr';}
function locale(){return (window.EnviesI18n&&window.EnviesI18n.locale)||'fr-CA';}
/* [fr,en,es,pt,de,it,nl,zh,ja,ko,ar,hi] */
var T={
title:['👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+','👑 DomVibe+'],
compat:['👑 Compatibilité','👑 Compatibility','👑 Compatibilidad','👑 Compatibilidade','👑 Kompatibilität','👑 Compatibilità','👑 Compatibiliteit','👑 兼容性','👑 相性','👑 궁합','👑 التوافق','👑 अनुकूलता'],
safety:['🛡️ Sécurité','🛡️ Safety','🛡️ Seguridad','🛡️ Segurança','🛡️ Sicherheit','🛡️ Sicurezza','🛡️ Veiligheid','🛡️ 安全','🛡️ 安全','🛡️ 안전','🛡️ السلامة','🛡️ सुरक्षा'],
events:['🎭 Soirées VIP','🎭 VIP parties','🎭 Fiestas VIP','🎭 Festas VIP','🎭 VIP-Partys','🎭 Feste VIP','🎭 VIP-feesten','🎭 VIP 聚会','🎭 VIPパーティー','🎭 VIP 파티','🎭 حفلات VIP','🎭 VIP पार्टियाँ'],
challenges:['🏆 Défis','🏆 Challenges','🏆 Desafíos','🏆 Desafios','🏆 Herausforderungen','🏆 Sfide','🏆 Uitdagingen','🏆 挑战','🏆 チャレンジ','🏆 도전','🏆 التحديات','🏆 चुनौतियाँ'],
notReady:['Pas encore activé : exécute phase12-differenciation-domvibe.sql dans Supabase. Le reste fonctionne normalement.','Not activated yet: run phase12-differenciation-domvibe.sql in Supabase. The rest works normally.','Aún no activado: ejecuta phase12-differenciation-domvibe.sql en Supabase.','Ainda não ativado: execute phase12-differenciation-domvibe.sql no Supabase.','Noch nicht aktiviert: phase12-differenciation-domvibe.sql in Supabase ausführen.','Non ancora attivo: esegui phase12-differenciation-domvibe.sql in Supabase.','Nog niet geactiveerd: voer phase12-differenciation-domvibe.sql uit in Supabase.','尚未启用：在 Supabase 运行 phase12-differenciation-domvibe.sql。','まだ有効化されていません：Supabaseで phase12-differenciation-domvibe.sql を実行してください。','아직 활성화되지 않았습니다: Supabase에서 phase12-differenciation-domvibe.sql 실행.','غير مفعّل بعد: نفّذ phase12-differenciation-domvibe.sql في Supabase.','अभी सक्रिय नहीं: Supabase में phase12-differenciation-domvibe.sql चलाएँ।'],
needApproved:['Ton profil doit être approuvé pour utiliser DomVibe+.','Your profile must be approved to use DomVibe+.','Tu perfil debe estar aprobado.','Seu perfil precisa ser aprovado.','Dein Profil muss genehmigt sein.','Il tuo profilo deve essere approvato.','Je profiel moet goedgekeurd zijn.','你的资料必须获批。','プロフィールの承認が必要です。','프로필 승인이 필요합니다.','يجب اعتماد ملفك.','प्रोफ़ाइल स्वीकृत होना चाहिए।'],
compatIntro:['Pourcentage calculé seulement avec les rôles et préférences que vous affichez tous les deux. Si un rôle est en mode Discrétion, aucun pourcentage n’est montré et rien ne peut être déduit.','Percentage calculated only from roles and preferences you both display. If a role is discreet, no percentage is shown and nothing can be inferred.','Porcentaje solo con roles y preferencias que ambos muestran. Si un rol es discreto, no se muestra porcentaje.','Percentual só com papéis e preferências que ambos exibem. Papel discreto = sem percentual.','Prozent nur aus Rollen und Vorlieben, die beide zeigen. Diskrete Rolle = kein Prozent.','Percentuale solo da ruoli e preferenze mostrati da entrambi. Ruolo discreto = nessuna percentuale.','Percentage alleen uit rollen en voorkeuren die jullie beiden tonen. Discreet = geen percentage.','仅根据双方都公开的角色和偏好计算。保密则不显示百分比。','両者が表示する役割と好みだけで計算。非表示なら％は出ません。','둘 다 공개한 역할과 선호만으로 계산. 비공개면 % 없음.','النسبة فقط من الأدوار والتفضيلات الظاهرة للطرفين. التكتم = لا نسبة.','प्रतिशत केवल दोनों द्वारा दिखाए गए रोल/पसंद से। गोपनीय = कोई प्रतिशत नहीं।'],
discreet:['🤫 Discrétion : pas de pourcentage','🤫 Discreet: no percentage','🤫 Discreción: sin porcentaje','🤫 Discrição: sem percentual','🤫 Diskret: kein Prozent','🤫 Discrezione: nessuna percentuale','🤫 Discreet: geen percentage','🤫 保密：无百分比','🤫 非表示：％なし','🤫 비공개: % 없음','🤫 تكتم: لا نسبة','🤫 गोपनीय: कोई प्रतिशत नहीं'],
excellent:['🔥 Excellente compatibilité','🔥 Excellent compatibility','🔥 Excelente compatibilidad','🔥 Excelente compatibilidade','🔥 Ausgezeichnete Kompatibilität','🔥 Compatibilità eccellente','🔥 Uitstekende compatibiliteit','🔥 极佳兼容','🔥 相性抜群','🔥 뛰어난 궁합','🔥 توافق ممتاز','🔥 उत्कृष्ट अनुकूलता'],
strong:['👑 Forte compatibilité','👑 Strong compatibility','👑 Fuerte compatibilidad','👑 Forte compatibilidade','👑 Starke Kompatibilität','👑 Forte compatibilità','👑 Sterke compatibiliteit','👑 强兼容','👑 強い相性','👑 강한 궁합','👑 توافق قوي','👑 मजबूत अनुकूलता'],
possible:['✨ Compatibilité possible','✨ Possible compatibility','✨ Compatibilidad posible','✨ Compatibilidade possível','✨ Mögliche Kompatibilität','✨ Compatibilità possibile','✨ Mogelijke compatibiliteit','✨ 可能兼容','✨ 相性の可能性','✨ 가능한 궁합','✨ توافق ممكن','✨ संभव अनुकूलता'],
low:['Compatibilité faible','Low compatibility','Compatibilidad baja','Compatibilidade baixa','Geringe Kompatibilität','Compatibilità bassa','Lage compatibiliteit','兼容性低','相性は低め','낮은 궁합','توافق منخفض','कम अनुकूलता'],
match:['❤️ Match','❤️ Match','❤️ Match','❤️ Match','❤️ Match','❤️ Match','❤️ Match','❤️ 匹配','❤️ マッチ','❤️ 매치','❤️ تطابق','❤️ मैच'],
roles:['rôles Dom/Soumis/Switch','Dom/Sub/Switch roles','roles Dom/Sumiso/Switch','papéis Dom/Sub/Switch','Dom/Sub/Switch-Rollen','ruoli Dom/Sub/Switch','Dom/Sub/Switch-rollen','Dom/Sub/Switch 角色','Dom/Sub/Switchの役割','Dom/Sub/Switch 역할','أدوار Dom/خاضع/Switch','Dom/अधीन/Switch रोल'],
positions:['positions','positions','posiciones','posições','Positionen','posizioni','posities','位置','ポジション','포지션','المواضع','पोज़िशन'],
practice:['pratique Safe/Bareback','Safe/Bareback practice','práctica Safe/Bareback','prática Safe/Bareback','Safe/Bareback-Praxis','pratica Safe/Bareback','Safe/Bareback-praktijk','Safe/Bareback 习惯','Safe/Barebackの習慣','Safe/Bareback 실천','ممارسة Safe/Bareback','Safe/Bareback प्रथा'],
desires:['envies affichées communes','shared displayed desires','deseos mostrados comunes','desejos exibidos comuns','gemeinsame gezeigte Wünsche','desideri mostrati comuni','gedeelde getoonde verlangens','共同公开愿望','共通の表示された欲求','공통 공개 욕구','رغبات ظاهرة مشتركة','साझा दिखाए गए इच्छाएँ'],
report:['🚨 Signaler','🚨 Report','🚨 Denunciar','🚨 Denunciar','🚨 Melden','🚨 Segnala','🚨 Melden','🚨 举报','🚨 通報','🚨 신고','🚨 إبلاغ','🚨 रिपोर्ट'],
escort:['🚫 Escorte / prostitution','🚫 Escort / prostitution','🚫 Escort / prostitución','🚫 Acompanhante / prostituição','🚫 Escort / Prostitution','🚫 Escort / prostituzione','🚫 Escort / prostitutie','🚫 陪护/卖淫','🚫 エスコート/売春','🚫 에스코트/성매매','🚫 مرافقة / دعارة','🚫 एस्कॉर्ट / वेश्यावृत्ति'],
block:['🚫 Bloquer','🚫 Block','🚫 Bloquear','🚫 Bloquear','🚫 Blockieren','🚫 Blocca','🚫 Blokkeren','🚫 拉黑','🚫 ブロック','🚫 차단','🚫 حظر','🚫 ब्लॉक'],
empty:['Rien pour le moment.','Nothing yet.','Nada por ahora.','Nada ainda.','Noch nichts.','Niente per ora.','Nog niets.','暂无。','まだありません。','아직 없습니다.','لا شيء بعد.','अभी कुछ नहीं।'],
save:['Enregistrer','Save','Guardar','Salvar','Speichern','Salva','Opslaan','保存','保存','저장','حفظ','सहेजें'],
saved:['✅ Enregistré.','✅ Saved.','✅ Guardado.','✅ Salvo.','✅ Gespeichert.','✅ Salvato.','✅ Opgeslagen.','✅ 已保存。','✅ 保存しました。','✅ 저장되었습니다.','✅ تم الحفظ.','✅ सहेजा गया।'],
error:['Erreur','Error','Error','Erro','Fehler','Errore','Fout','错误','エラー','오류','خطأ','त्रुटि'],
safetyIntro:['Ta carte est privée par défaut. Elle est montrée seulement à tes matchs réciproques si tu actives le partage. Le check-in ne contient ni GPS ni adresse exacte.','Your card is private by default. It is shown only to reciprocal matches if you enable sharing. Check-ins contain no GPS or exact address.','Tu tarjeta es privada por defecto y solo se muestra a matches si activas compartir. Sin GPS ni dirección exacta.','Seu cartão é privado por padrão e só aparece para matches se você compartilhar. Sem GPS ou endereço exato.','Deine Karte ist standardmäßig privat und nur für Matches sichtbar, wenn du teilst. Kein GPS, keine genaue Adresse.','La tua scheda è privata e visibile solo ai match se condividi. Niente GPS o indirizzo esatto.','Je kaart is privé en alleen zichtbaar voor matches als je deelt. Geen GPS of exact adres.','卡片默认私密，仅在你开启分享时给互配对象看。无 GPS 或确切地址。','カードは既定で非公開。共有をオンにした相互マッチだけに見えます。GPS・正確な住所なし。','카드는 기본 비공개이며 공유 시 상호 매치만 봅니다. GPS·정확한 주소 없음.','بطاقتك خاصة افتراضيًا وتظهر فقط للمتطابقين إذا شاركتها. لا GPS ولا عنوان دقيق.','कार्ड डिफ़ॉल्ट निजी है, साझा करने पर केवल मैच देखते हैं। GPS/सटीक पता नहीं।'],
hardLimits:['🚫 Limites strictes (jamais)','🚫 Hard limits (never)','🚫 Límites estrictos (nunca)','🚫 Limites rígidos (nunca)','🚫 Harte Grenzen (nie)','🚫 Limiti rigidi (mai)','🚫 Harde grenzen (nooit)','🚫 严格界限（绝不）','🚫 絶対の限界','🚫 엄격한 한계 (절대 안 됨)','🚫 حدود صارمة (أبدًا)','🚫 कठोर सीमाएँ (कभी नहीं)'],
softLimits:['⚠️ Limites souples (avec prudence)','⚠️ Soft limits (with care)','⚠️ Límites suaves','⚠️ Limites suaves','⚠️ Weiche Grenzen','⚠️ Limiti morbidi','⚠️ Zachte grenzen','⚠️ 软界限','⚠️ ソフトな限界','⚠️ 부드러운 한계','⚠️ حدود مرنة','⚠️ नरम सीमाएँ'],
safeWord:['🛑 Mot de sécurité','🛑 Safe word','🛑 Palabra de seguridad','🛑 Palavra de segurança','🛑 Safeword','🛑 Parola di sicurezza','🛑 Veiligheidswoord','🛑 安全词','🛑 セーフワード','🛑 안전 단어','🛑 كلمة الأمان','🛑 सुरक्षा शब्द'],
safeSignal:['✋ Signal non verbal','✋ Non-verbal signal','✋ Señal no verbal','✋ Sinal não verbal','✋ Nonverbales Signal','✋ Segnale non verbale','✋ Non-verbaal signaal','✋ 非语言信号','✋ 非言語サイン','✋ 비언어 신호','✋ إشارة غير لفظية','✋ अशाब्दिक संकेत'],
aftercare:['💙 Aftercare souhaité','💙 Desired aftercare','💙 Aftercare deseado','💙 Aftercare desejado','💙 Gewünschte Aftercare','💙 Aftercare desiderato','💙 Gewenste aftercare','💙 希望的照护','💙 希望するアフターケア','💙 원하는 애프터케어','💙 الرعاية اللاحقة المطلوبة','💙 वांछित आफ्टरकेयर'],
shareMatches:['Partager ma carte avec mes matchs réciproques','Share my card with reciprocal matches','Compartir mi tarjeta con matches','Compartilhar meu cartão com matches','Karte mit Matches teilen','Condividi scheda con i match','Kaart delen met matches','与互配对象分享卡片','相互マッチとカードを共有','상호 매치와 카드 공유','مشاركة بطاقتي مع المتطابقين','मैचों के साथ कार्ड साझा करें'],
matchCards:['Cartes de mes matchs et consentement','My matches’ cards and consent','Tarjetas de matches y consentimiento','Cartões dos matches e consentimento','Karten meiner Matches und Konsens','Schede dei match e consenso','Kaarten van matches en toestemming','匹配对象卡片与同意','マッチのカードと同意','매치 카드와 동의','بطاقات المتطابقين والموافقة','मैच कार्ड और सहमति'],
limitsRead:['J’ai lu ses limites','I read their limits','Leí sus límites','Li os limites','Grenzen gelesen','Ho letto i limiti','Grenzen gelezen','已读界限','限界を読んだ','한계를 읽음','قرأت الحدود','सीमाएँ पढ़ीं'],
safeAgreed:['Mot de sécurité convenu','Safe word agreed','Palabra acordada','Palavra combinada','Safeword vereinbart','Parola concordata','Veiligheidswoord afgesproken','已约定安全词','セーフワード合意','안전 단어 합의','كلمة الأمان متفق عليها','सुरक्षा शब्द सहमत'],
checkinAgreed:['Check-in convenu','Check-in agreed','Check-in acordado','Check-in combinado','Check-in vereinbart','Check-in concordato','Check-in afgesproken','已约定签到','チェックイン合意','체크인 합의','تسجيل الوصول متفق عليه','चेक-इन सहमत'],
theyConfirmed:['Il a confirmé','They confirmed','Confirmó','Confirmou','Bestätigt','Ha confermato','Bevestigd','对方已确认','相手が確認','상대가 확인','أكّد','उन्होंने पुष्टि की'],
checkins:['📍 Mes check-ins','📍 My check-ins','📍 Mis check-ins','📍 Meus check-ins','📍 Meine Check-ins','📍 I miei check-in','📍 Mijn check-ins','📍 我的签到','📍 チェックイン','📍 내 체크인','📍 تسجيلات وصولي','📍 मेरे चेक-इन'],
checkinTitle:['Titre (ex. Rencontre samedi)','Title (e.g. Saturday meetup)','Título','Título','Titel','Titolo','Titel','标题','タイトル','제목','العنوان','शीर्षक'],
placeApprox:['Lieu approximatif (quartier/ville, pas d’adresse exacte)','Approximate place (area/city, no exact address)','Lugar aproximado','Local aproximado','Ungefährer Ort','Luogo approssimativo','Benaderende plaats','大致地点','大まかな場所','대략적인 장소','مكان تقريبي','अनुमानित स्थान'],
start:['Début','Start','Inicio','Início','Beginn','Inizio','Start','开始','開始','시작','البداية','शुरुआत'],
end:['Fin prévue','Expected end','Fin previsto','Fim previsto','Geplantes Ende','Fine prevista','Verwacht einde','预计结束','終了予定','예정 종료','النهاية المتوقعة','अपेक्षित समाप्ति'],
withMatch:['Avec ce match (optionnel)','With this match (optional)','Con este match (opcional)','Com este match (opcional)','Mit diesem Match (optional)','Con questo match (opzionale)','Met deze match (optioneel)','与此匹配对象（可选）','このマッチと（任意）','이 매치와 (선택)','مع هذا المتطابق (اختياري)','इस मैच के साथ (वैकल्पिक)'],
shareCheckin:['Partager ce check-in avec ce match','Share this check-in with this match','Compartir check-in con este match','Compartilhar check-in com este match','Check-in mit Match teilen','Condividi check-in con match','Check-in delen met match','与匹配对象分享签到','マッチとチェックイン共有','매치와 체크인 공유','مشاركة تسجيل الوصول مع المتطابق','मैच के साथ चेक-इन साझा करें'],
note:['Note privée','Private note','Nota privada','Nota privada','Private Notiz','Nota privata','Privénotitie','私人备注','プライベートメモ','개인 메모','ملاحظة خاصة','निजी नोट'],
createCheckin:['Créer le check-in','Create check-in','Crear check-in','Criar check-in','Check-in erstellen','Crea check-in','Check-in maken','创建签到','チェックイン作成','체크인 만들기','إنشاء تسجيل وصول','चेक-इन बनाएँ'],
overdue:['⚠️ En retard : contacte la personne ou les secours si tu es inquiet.','⚠️ Overdue: contact them or emergency services if worried.','⚠️ Atrasado: contacta o llama a emergencias si preocupa.','⚠️ Atrasado: contate ou ligue emergência se preocupado.','⚠️ Überfällig: kontaktiere die Person oder Notruf bei Sorge.','⚠️ In ritardo: contatta o chiama emergenza se preoccupato.','⚠️ Te laat: neem contact op of bel noodnummer bij zorgen.','⚠️ 已逾期：如担心请联系对方或紧急服务。','⚠️ 期限超過：心配なら連絡または緊急通報を。','⚠️ 지연: 걱정되면 연락하거나 긴급 신고하세요.','⚠️ متأخر: اتصل بالشخص أو الطوارئ عند القلق.','⚠️ देर: चिंता हो तो संपर्क/आपातकालीन सेवा।'],
planned:['Planifié','Planned','Planificado','Planejado','Geplant','Pianificato','Gepland','已计划','予定','예정','مخطط','योजनाबद्ध'],
active:['Actif','Active','Activo','Ativo','Aktiv','Attivo','Actief','进行中','進行中','활성','نشط','सक्रिय'],
completed:['Terminé','Completed','Completado','Concluído','Abgeschlossen','Completato','Voltooid','已完成','完了','완료','مكتمل','पूरा'],
cancelled:['Annulé','Cancelled','Cancelado','Cancelado','Abgesagt','Annullato','Geannuleerd','已取消','キャンセル','취소됨','ملغي','रद्द'],
eventsIntro:['Soirées chaudes organisées par des membres VIP/Premium, modérées avant publication. Ville et quartier publics; adresse exacte seulement pour les invités approuvés par l’organisateur. Aucune prostitution ni paiement pour services sexuels.','Hot parties organized by VIP/Premium members, moderated before publication. City/area public; exact address only for guests approved by the organizer. No prostitution or payment for sexual services.','Fiestas organizadas por VIP/Premium, moderadas antes de publicar. Ciudad/zona públicas; dirección exacta solo para invitados aprobados. Sin prostitución ni pago por servicios sexuales.','Festas de membros VIP/Premium, moderadas antes da publicação. Cidade/bairro públicos; endereço exato só para convidados aprovados. Sem prostituição ou pagamento por serviços sexuais.','Partys von VIP/Premium-Mitgliedern, vor Veröffentlichung moderiert. Stadt/Viertel öffentlich; genaue Adresse nur für genehmigte Gäste. Keine Prostitution/Bezahlung für Sex.','Feste di membri VIP/Premium, moderate prima della pubblicazione. Città/quartiere pubblici; indirizzo esatto solo per invitati approvati. Nessuna prostituzione/pagamento per sesso.','Feesten van VIP/Premium-leden, gemodereerd vóór publicatie. Stad/wijk openbaar; exact adres alleen voor goedgekeurde gasten. Geen prostitutie/betaling voor seks.','VIP/Premium 会员举办，发布前审核。城市/区域公开；确切地址仅给获批客人。禁止卖淫或性服务付款。','VIP/Premium会員主催、公開前審査。市・地区は公開、正確な住所は承認ゲストのみ。売春・性的サービスへの支払い禁止。','VIP/Premium 회원 주최, 공개 전 검수. 도시/지역 공개, 정확한 주소는 승인 게스트만. 성매매·성서비스 결제 금지.','حفلات ينظمها أعضاء VIP/Premium وتُراجع قبل النشر. المدينة/الحي علنيان والعنوان الدقيق للضيوف المعتمدين فقط. لا دعارة ولا دفع مقابل خدمات جنسية.','VIP/Premium सदस्यों की पार्टियाँ, प्रकाशन से पहले मॉडरेशन। शहर/क्षेत्र सार्वजनिक; सटीक पता केवल स्वीकृत मेहमानों को। वेश्यावृत्ति/यौन सेवा भुगतान नहीं।'],
photoRequired:['📸 Photo publique approuvée obligatoire pour organiser et s’inscrire : visage visible, aucune nudité. Ajoute-la dans Mon profil et attends son approbation.','📸 Approved public photo required to organize and register: face visible, no nudity. Add it in My profile and wait for approval.','📸 Foto pública aprobada obligatoria para organizar e inscribirse: rostro visible, sin desnudez.','📸 Foto pública aprovada obrigatória para organizar e inscrever-se: rosto visível, sem nudez.','📸 Genehmigtes öffentliches Foto Pflicht zum Organisieren/Anmelden: Gesicht sichtbar, keine Nacktheit.','📸 Foto pubblica approvata obbligatoria per organizzare/iscriversi: viso visibile, nessuna nudità.','📸 Goedgekeurde openbare foto verplicht om te organiseren/in te schrijven: gezicht zichtbaar, geen naaktheid.','📸 组织和报名必须有获批公开照片：露脸、无裸露。','📸 主催・登録には承認済み公開写真が必須：顔が見える、裸なし。','📸 주최·등록에는 승인된 공개 사진 필수: 얼굴 보임, 노출 없음.','📸 صورة عامة معتمدة إلزامية للتنظيم والتسجيل: وجه ظاهر بلا عُري.','📸 आयोजन/पंजीकरण हेतु स्वीकृत सार्वजनिक फ़ोटो अनिवार्य: चेहरा दिखे, नग्नता नहीं।'],
vipOnly:['👑 Seuls les membres VIP/Premium peuvent organiser une soirée.','👑 Only VIP/Premium members can organize a party.','👑 Solo VIP/Premium pueden organizar.','👑 Só VIP/Premium podem organizar.','👑 Nur VIP/Premium können organisieren.','👑 Solo VIP/Premium possono organizzare.','👑 Alleen VIP/Premium kunnen organiseren.','👑 只有 VIP/Premium 可组织。','👑 主催はVIP/Premiumのみ。','👑 주최는 VIP/Premium만 가능.','👑 التنظيم لأعضاء VIP/Premium فقط.','👑 आयोजन केवल VIP/Premium कर सकते हैं।'],
organize:['👑 Organiser ma soirée VIP','👑 Organize my VIP party','👑 Organizar mi fiesta VIP','👑 Organizar minha festa VIP','👑 Meine VIP-Party organisieren','👑 Organizza la mia festa VIP','👑 Mijn VIP-feest organiseren','👑 组织我的 VIP 聚会','👑 VIPパーティーを主催','👑 내 VIP 파티 주최','👑 تنظيم حفلتي VIP','👑 मेरी VIP पार्टी आयोजित करें'],
eventTitle:['Titre de la soirée','Party title','Título de la fiesta','Título da festa','Party-Titel','Titolo della festa','Feesttitel','聚会标题','パーティー名','파티 제목','عنوان الحفلة','पार्टी शीर्षक'],
description:['Description','Description','Descripción','Descrição','Beschreibung','Descrizione','Beschrijving','描述','説明','설명','الوصف','विवरण'],
category:['Catégorie','Category','Categoría','Categoria','Kategorie','Categoria','Categorie','类别','カテゴリ','카테고리','الفئة','श्रेणी'],
city:['Ville publique','Public city','Ciudad pública','Cidade pública','Öffentliche Stadt','Città pubblica','Openbare stad','公开城市','公開する市','공개 도시','المدينة العلنية','सार्वजनिक शहर'],
neighborhood:['Quartier public','Public neighborhood','Barrio público','Bairro público','Öffentliches Viertel','Quartiere pubblico','Openbare wijk','公开区域','公開する地区','공개 동네','الحي العلني','सार्वजनिक क्षेत्र'],
venue:['Lieu public approximatif (ex. loft privé)','Approximate public venue (e.g. private loft)','Lugar público aproximado','Local público aproximado','Ungefährer öffentlicher Ort','Luogo pubblico approssimativo','Benaderende openbare locatie','大致公开地点','大まかな公開場所','대략적인 공개 장소','مكان علني تقريبي','अनुमानित सार्वजनिक स्थान'],
exactAddress:['🔒 Adresse exacte (invités approuvés seulement)','🔒 Exact address (approved guests only)','🔒 Dirección exacta (solo invitados aprobados)','🔒 Endereço exato (só convidados aprovados)','🔒 Genaue Adresse (nur genehmigte Gäste)','🔒 Indirizzo esatto (solo invitati approvati)','🔒 Exact adres (alleen goedgekeurde gasten)','🔒 确切地址（仅获批客人）','🔒 正確な住所（承認ゲストのみ）','🔒 정확한 주소 (승인 게스트만)','🔒 العنوان الدقيق (للضيوف المعتمدين فقط)','🔒 सटीक पता (केवल स्वीकृत मेहमान)'],
capacity:['Capacité','Capacity','Capacidad','Capacidade','Kapazität','Capacità','Capaciteit','容量','定員','정원','السعة','क्षमता'],
rules:['Règles consentement, limites, mot de sécurité','Consent, limits and safe-word rules','Reglas de consentimiento, límites y palabra segura','Regras de consentimento, limites e palavra segura','Regeln zu Konsens, Grenzen, Safeword','Regole consenso, limiti, parola sicura','Regels toestemming, grenzen, veiligheidswoord','同意、界限和安全词规则','同意・限界・セーフワードのルール','동의·한계·안전 단어 규칙','قواعد الموافقة والحدود وكلمة الأمان','सहमति, सीमाएँ और सुरक्षा शब्द नियम'],
propose:['Envoyer à la modération','Send to moderation','Enviar a moderación','Enviar para moderação','An Moderation senden','Invia alla moderazione','Naar moderatie sturen','发送审核','審査へ送信','검수 제출','إرسال للمراجعة','मॉडरेशन को भेजें'],
pendingMod:['⏳ En attente de modération','⏳ Pending moderation','⏳ Pendiente de moderación','⏳ Aguardando moderação','⏳ Moderation ausstehend','⏳ In attesa di moderazione','⏳ Wacht op moderatie','⏳ 待审核','⏳ 審査待ち','⏳ 검수 대기','⏳ بانتظار المراجعة','⏳ मॉडरेशन लंबित'],
approvedEvent:['✅ Approuvée','✅ Approved','✅ Aprobada','✅ Aprovada','✅ Genehmigt','✅ Approvata','✅ Goedgekeurd','✅ 已批准','✅ 承認済み','✅ 승인됨','✅ معتمدة','✅ स्वीकृत'],
places:['places restantes','places left','lugares restantes','lugares restantes','Plätze frei','posti rimasti','plaatsen over','剩余名额','残り席','남은 자리','أماكن متبقية','स्थान शेष'],
register:['Demander à participer','Request to join','Solicitar participar','Solicitar participar','Teilnahme anfragen','Richiedi di partecipare','Deelname aanvragen','申请参加','参加を申請','참가 신청','طلب المشاركة','भाग लेने का अनुरोध'],
pendingGuest:['⏳ Inscription en attente de l’organisateur','⏳ Registration pending organizer approval','⏳ Inscripción pendiente del organizador','⏳ Inscrição aguardando organizador','⏳ Anmeldung wartet auf Organisator','⏳ Iscrizione in attesa dell’organizzatore','⏳ Inschrijving wacht op organisator','⏳ 报名待组织者批准','⏳ 主催者の承認待ち','⏳ 주최자 승인 대기','⏳ التسجيل بانتظار المنظم','⏳ आयोजक की स्वीकृति लंबित'],
approvedGuest:['✅ Invité approuvé','✅ Approved guest','✅ Invitado aprobado','✅ Convidado aprovado','✅ Genehmigter Gast','✅ Invitato approvato','✅ Goedgekeurde gast','✅ 获批客人','✅ 承認ゲスト','✅ 승인 게스트','✅ ضيف معتمد','✅ स्वीकृत मेहमान'],
rejectedGuest:['Inscription refusée','Registration declined','Inscripción rechazada','Inscrição recusada','Anmeldung abgelehnt','Iscrizione rifiutata','Inschrijving afgewezen','报名被拒','登録却下','등록 거절','التسجيل مرفوض','पंजीकरण अस्वीकृत'],
cancelRsvp:['Annuler mon inscription','Cancel my registration','Cancelar mi inscripción','Cancelar minha inscrição','Anmeldung stornieren','Annulla iscrizione','Inschrijving annuleren','取消报名','登録をキャンセル','등록 취소','إلغاء تسجيلي','पंजीकरण रद्द करें'],
registrations:['👥 Inscriptions','👥 Registrations','👥 Inscripciones','👥 Inscrições','👥 Anmeldungen','👥 Iscrizioni','👥 Inschrijvingen','👥 报名','👥 登録者','👥 등록','👥 التسجيلات','👥 पंजीकरण'],
approve:['Approuver','Approve','Aprobar','Aprovar','Genehmigen','Approva','Goedkeuren','批准','承認','승인','اعتماد','स्वीकृत करें'],
reject:['Refuser','Decline','Rechazar','Recusar','Ablehnen','Rifiuta','Afwijzen','拒绝','却下','거절','رفض','अस्वीकार करें'],
cancelEvent:['Annuler ma soirée','Cancel my party','Cancelar mi fiesta','Cancelar minha festa','Party absagen','Annulla festa','Feest annuleren','取消聚会','パーティーをキャンセル','파티 취소','إلغاء حفلتي','पार्टी रद्द करें'],
organizer:['Organisateur','Organizer','Organizador','Organizador','Organisator','Organizzatore','Organisator','组织者','主催者','주최자','المنظم','आयोजक'],
challengesIntro:['Défis non explicites basés sur le consentement, la sécurité et la communauté. Tes badges sont masqués par défaut.','Non-explicit challenges based on consent, safety and community. Badges are hidden by default.','Desafíos no explícitos de consentimiento, seguridad y comunidad. Insignias ocultas por defecto.','Desafios não explícitos de consentimento, segurança e comunidade. Selos ocultos por padrão.','Nicht explizite Herausforderungen zu Konsens, Sicherheit, Community. Badges standardmäßig versteckt.','Sfide non esplicite su consenso, sicurezza, comunità. Badge nascosti di default.','Niet-expliciete uitdagingen over toestemming, veiligheid, community. Badges standaard verborgen.','基于同意、安全和社区的非露骨挑战。徽章默认隐藏。','同意・安全・コミュニティの非露骨チャレンジ。バッジは既定で非表示。','동의·안전·커뮤니티 기반 비노골적 도전. 배지는 기본 숨김.','تحديات غير صريحة حول الموافقة والسلامة والمجتمع. الشارات مخفية افتراضيًا.','सहमति, सुरक्षा, समुदाय पर गैर-स्पष्ट चुनौतियाँ। बैज डिफ़ॉल्ट छिपे हैं।'],
points:['points','points','puntos','pontos','Punkte','punti','punten','分','ポイント','점','نقاط','अंक'],
doneBadge:['✅ Badge obtenu','✅ Badge earned','✅ Insignia obtenida','✅ Selo obtido','✅ Badge erhalten','✅ Badge ottenuto','✅ Badge behaald','✅ 已获得徽章','✅ バッジ獲得','✅ 배지 획득','✅ شارة مكتسبة','✅ बैज मिला'],
showBadges:['Afficher mes badges aux membres','Show my badges to members','Mostrar mis insignias','Mostrar meus selos','Badges Mitgliedern zeigen','Mostra badge ai membri','Badges aan leden tonen','向会员显示徽章','会員にバッジを表示','회원에게 배지 표시','إظهار شاراتي للأعضاء','सदस्यों को बैज दिखाएँ'],
adminEvents:['🎭 Soirées VIP en attente','🎭 Pending VIP parties','🎭 Fiestas VIP pendientes','🎭 Festas VIP pendentes','🎭 VIP-Partys ausstehend','🎭 Feste VIP in attesa','🎭 VIP-feesten in behandeling','🎭 待审 VIP 聚会','🎭 審査待ちVIPパーティー','🎭 검수 대기 VIP 파티','🎭 حفلات VIP بانتظار المراجعة','🎭 लंबित VIP पार्टियाँ'],
rewardTitle:['🎁 Récompense : 1 semaine VIP gratuite','🎁 Reward: 1 free VIP week','🎁 Recompensa: 1 semana VIP gratis','🎁 Recompensa: 1 semana VIP grátis','🎁 Belohnung: 1 Woche VIP gratis','🎁 Premio: 1 settimana VIP gratuita','🎁 Beloning: 1 week gratis VIP','🎁 奖励：免费 VIP 一周','🎁 特典：VIP 1週間無料','🎁 보상: VIP 1주 무료','🎁 مكافأة: أسبوع VIP مجاني','🎁 इनाम: 1 सप्ताह VIP मुफ़्त'],
rewardProgress:['Termine tous les défis ({done}/{total}) pour recevoir 1 semaine VIP/Premium gratuite, une seule fois. Si tu es déjà Premium, elle s’ajoute après ta date de fin.','Complete every challenge ({done}/{total}) to receive 1 free VIP/Premium week, once only. If you are already Premium, it is added after your current end date.','Completa todos los desafíos ({done}/{total}) para recibir 1 semana VIP/Premium gratis, una sola vez. Si ya eres Premium, se añade después de tu fecha de fin.','Complete todos os desafios ({done}/{total}) para receber 1 semana VIP/Premium grátis, uma única vez. Se já for Premium, ela é adicionada após a data final atual.','Schließe alle Herausforderungen ab ({done}/{total}) und erhalte einmalig 1 Woche VIP/Premium gratis. Bist du schon Premium, wird sie an dein aktuelles Enddatum angehängt.','Completa tutte le sfide ({done}/{total}) per ricevere 1 settimana VIP/Premium gratuita, una sola volta. Se sei già Premium, si aggiunge dopo la data di fine attuale.','Voltooi alle uitdagingen ({done}/{total}) en ontvang eenmalig 1 week gratis VIP/Premium. Ben je al Premium, dan komt ze na je huidige einddatum.','完成全部挑战（{done}/{total}），即可获得一次免费 VIP/Premium 一周。已是 Premium 时，将加在当前到期日之后。','すべてのチャレンジ（{done}/{total}）を完了すると、VIP/Premium 1週間無料を1回受け取れます。すでにPremiumの場合は現在の終了日の後に追加されます。','모든 도전을 완료하면({done}/{total}) VIP/Premium 1주 무료를 한 번 받습니다. 이미 Premium이면 현재 종료일 뒤에 추가됩니다.','أكمل كل التحديات ({done}/{total}) لتحصل مرة واحدة على أسبوع VIP/Premium مجاني. إذا كنت Premium بالفعل، يُضاف بعد تاريخ انتهائك الحالي.','सभी चुनौतियाँ पूरी करें ({done}/{total}) और एक बार 1 सप्ताह VIP/Premium मुफ़्त पाएँ। यदि आप पहले से Premium हैं, तो यह आपकी वर्तमान समाप्ति तिथि के बाद जुड़ेगा।'],
rewardGrantedNow:['🎉 Bravo ! Tous les défis sont terminés : ta semaine VIP/Premium gratuite est activée.','🎉 Well done! Every challenge is complete: your free VIP/Premium week is active.','🎉 ¡Enhorabuena! Todos los desafíos están completos: tu semana VIP/Premium gratis está activa.','🎉 Parabéns! Todos os desafios estão completos: sua semana VIP/Premium grátis está ativa.','🎉 Glückwunsch! Alle Herausforderungen sind geschafft: deine kostenlose VIP/Premium-Woche ist aktiv.','🎉 Complimenti! Tutte le sfide sono complete: la tua settimana VIP/Premium gratuita è attiva.','🎉 Gefeliciteerd! Alle uitdagingen zijn voltooid: je gratis VIP/Premium-week is actief.','🎉 太棒了！全部挑战已完成：免费 VIP/Premium 一周已激活。','🎉 おめでとう！すべてのチャレンジ完了：VIP/Premium 1週間無料が有効になりました。','🎉 축하합니다! 모든 도전 완료: 무료 VIP/Premium 1주가 활성화되었습니다.','🎉 أحسنت! اكتملت كل التحديات: أسبوع VIP/Premium المجاني مفعّل.','🎉 बधाई हो! सभी चुनौतियाँ पूरी: आपका मुफ़्त VIP/Premium सप्ताह सक्रिय है।'],
rewardGranted:['👑 Badge Récompense VIP obtenu : semaine gratuite déjà accordée.','👑 VIP Reward badge earned: free week already granted.','👑 Insignia Recompensa VIP obtenida: semana gratis ya concedida.','👑 Selo Recompensa VIP obtido: semana grátis já concedida.','👑 VIP-Belohnungsbadge erhalten: kostenlose Woche bereits gewährt.','👑 Badge Premio VIP ottenuto: settimana gratuita già concessa.','👑 VIP-beloningbadge behaald: gratis week al toegekend.','👑 已获得 VIP 奖励徽章：免费一周已发放。','👑 VIP特典バッジ獲得：無料1週間は付与済みです。','👑 VIP 보상 배지 획득: 무료 1주가 이미 지급되었습니다.','👑 شارة مكافأة VIP مكتسبة: الأسبوع المجاني مُنح بالفعل.','👑 VIP इनाम बैज मिला: मुफ़्त सप्ताह पहले ही दिया गया है।'],
rewardUntil:['Premium/VIP jusqu’au','Premium/VIP until','Premium/VIP hasta','Premium/VIP até','Premium/VIP bis','Premium/VIP fino al','Premium/VIP tot','Premium/VIP 至','Premium/VIP 期限','Premium/VIP 종료일','Premium/VIP حتى','Premium/VIP तक'],
rewardPending:['La récompense d’1 semaine VIP gratuite pour tous les défis terminés doit encore être activée côté serveur.','The 1 free VIP week reward for completing every challenge still needs server activation.','La recompensa de 1 semana VIP gratis por completar todos los desafíos aún debe activarse en el servidor.','A recompensa de 1 semana VIP grátis por completar todos os desafios ainda precisa ser ativada no servidor.','Die Belohnung von 1 Woche VIP gratis für alle Herausforderungen muss noch serverseitig aktiviert werden.','Il premio di 1 settimana VIP gratuita per tutte le sfide deve ancora essere attivato sul server.','De beloning van 1 week gratis VIP voor alle uitdagingen moet nog op de server worden geactiveerd.','完成全部挑战奖励免费 VIP 一周仍需在服务器端激活。','すべてのチャレンジ完了でVIP 1週間無料の特典は、サーバー側の有効化がまだ必要です。','모든 도전 완료 시 VIP 1주 무료 보상은 아직 서버 활성화가 필요합니다.','مكافأة أسبوع VIP المجاني لإكمال كل التحديات ما زالت تحتاج إلى تفعيل على الخادم.','सभी चुनौतियाँ पूरी करने पर 1 सप्ताह VIP मुफ़्त इनाम अभी सर्वर पर सक्रिय करना बाकी है।'],
adminReports:['🚨 Signalements soirées','🚨 Party reports','🚨 Denuncias de fiestas','🚨 Denúncias de festas','🚨 Party-Meldungen','🚨 Segnalazioni feste','🚨 Feestmeldingen','🚨 聚会举报','🎭 パーティー通報','🚨 파티 신고','🚨 بلاغات الحفلات','🚨 पार्टी रिपोर्ट']
};
function tr(k){var a=T[k];if(!a)return k;var i=LANGS.indexOf(lang());return a[i]||a[0];}
function esc(v){return typeof escapeHtml==='function'?escapeHtml(v):String(v==null?'':v).replace(/[&<>"]/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c];});}
function el(id){return document.getElementById(id);}
function rpc(name,args){return client.rpc(name,args||{});}
function isMissing(e){return typeof isMissingFunction==='function'&&isMissingFunction(e);}
function errText(e){if(isMissing(e))return tr('notReady');
 var d=(typeof cleanErrorDetail==='function')?cleanErrorDetail(e):{code:'',message:(e&&e.message)||''};
 return tr('error')+(d.code?' ('+d.code+')':'')+' : '+(d.message||'');}
function msg(text,ok){var n=el('domPlusMsg');if(n){n.textContent=text;n.className='msg '+(ok?'ok':'err');}}
function fmtDate(v){try{return new Intl.DateTimeFormat(locale(),{dateStyle:'medium',timeStyle:'short'}).format(new Date(v));}catch(e){return String(v||'');}}
function localInputValue(date){var d=new Date(date);d.setMinutes(d.getMinutes()-d.getTimezoneOffset());return d.toISOString().slice(0,16);}
var ready=null,eligibility=null,matchCards=[];
function probe(){if(ready!==null)return Promise.resolve(ready);
 return rpc('phase12_ready').then(function(r){ready=!r.error;return ready;}).catch(function(){ready=false;return false;});}
function approved(){return typeof currentProfile!=='undefined'&&currentProfile&&currentProfile.status==='approved';}
function photoUrl(path){if(!path||typeof signedPhotoUrl!=='function')return Promise.resolve('');
 return signedPhotoUrl(path).catch(function(){return '';});}
function reportButtons(id,pseudo){
 return '<div class="commActions"><button type="button" class="secondary" data-plus-report="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('report')+'</button>'
 +'<button type="button" class="dangerGhost" data-plus-escort="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('escort')+'</button>'
 +'<button type="button" class="dangerGhost" data-plus-block="'+esc(id)+'" data-pseudo="'+esc(pseudo)+'">'+tr('block')+'</button></div>';}
function bindReportButtons(root,after){
 root.querySelectorAll('[data-plus-report]').forEach(function(b){b.onclick=function(){
  if(typeof openReport==='function')openReport({profile_id:b.dataset.plusReport,pseudo:b.dataset.pseudo},'domPlusMsg');};});
 root.querySelectorAll('[data-plus-escort]').forEach(function(b){b.onclick=function(){
  if(typeof openReport==='function')openReport({profile_id:b.dataset.plusEscort,pseudo:b.dataset.pseudo},'domPlusMsg','prostitution-escorte');};});
 root.querySelectorAll('[data-plus-block]').forEach(function(b){b.onclick=function(){
  if(!confirm(tr('block')+' '+b.dataset.pseudo+' ?'))return;
  rpc('block_profile',{p_target_id:b.dataset.plusBlock}).then(function(r){
   if(r.error)msg(errText(r.error),false);else{msg(tr('saved'),true);if(after)after();}});};});
}
function buildUI(){
 if(el('domPlusCard'))return;
 var style=document.createElement('style');
 style.textContent='.plusTabs{display:flex;flex-wrap:wrap;gap:6px;margin:12px 0}.plusTabs button{width:auto;flex:1 1 22%;margin:0;padding:10px 5px;font-size:13px;background:#2a2a2f}'
 +'.plusTabs button.active{background:linear-gradient(90deg,#d90416,#ff5a1f)}'
 +'.compatScore{font-size:42px;font-weight:900;color:#f5c542;line-height:1}.compatBar{height:12px;border-radius:99px;background:#333;overflow:hidden;margin:10px 0}.compatBar i{display:block;height:100%;background:linear-gradient(90deg,#d90416,#f5c542)}'
 +'.plusGrid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px}.plusCard{border:1px solid #f5c54266;border-radius:16px;padding:12px;background:#111014cc}'
 +'.plusPhoto{width:76px;height:76px;object-fit:cover;border-radius:50%;border:3px solid #f5c542}'
 +'.rewardBanner{display:flex;gap:14px;align-items:center;text-align:left;border:2px solid #f5c542;border-radius:18px;padding:14px;margin:12px 0;background:linear-gradient(135deg,#1a0b2e,#111014 55%,#3a0505);box-shadow:0 0 22px #f5c54255}'
 +'.rewardLogo{width:76px;height:76px;flex:0 0 76px;object-fit:cover;border-radius:18px;border:2px solid #f5c542;background:#111}'
 +'.rewardWordmark{font-size:24px;font-weight:900;letter-spacing:.5px;color:#fff}.rewardWordmark b{color:#f5c542}'
 +'.rewardBadge{display:inline-flex;gap:8px;align-items:center;border:1px solid #f5c542;border-radius:999px;padding:5px 12px 5px 5px;margin-top:8px;background:#0008;font-weight:800}'
 +'.rewardBadge img{width:34px;height:34px;border-radius:50%;object-fit:cover;border:2px solid #f5c542}';
 document.head.appendChild(style);
 var card=document.createElement('section');
 card.id='domPlusCard';card.className='card hidden';card.setAttribute('data-no-i18n','');card.setAttribute('data-nosnippet','');
 card.innerHTML='<h2>'+tr('title')+'</h2><div class="prideBar" aria-hidden="true"></div>'
 +'<div class="plusTabs">'+['compat','safety','events','challenges'].map(function(k,i){
   return '<button type="button" data-plus-tab="'+k+'"'+(i===0?' class="active"':'')+'>'+tr(k)+'</button>';}).join('')
 +'</div><div id="domPlusMsg" class="msg"></div><div id="domPlusBody"></div>';
 var admin=el('adminCard');
 if(admin&&admin.parentNode)admin.parentNode.insertBefore(card,admin);
 else document.querySelector('main').appendChild(card);
 var nav=el('appNav');
 if(nav&&!el('domPlusNavButton')){
  var b=document.createElement('button');b.type='button';b.id='domPlusNavButton';
  b.textContent=tr('title');b.setAttribute('data-no-i18n','');
  var profileBtn=nav.querySelector('[data-view="profile"]');
  if(profileBtn)nav.insertBefore(b,profileBtn);else nav.appendChild(b);
  b.onclick=showPlus;
  nav.querySelectorAll('button[data-view]').forEach(function(x){
   x.addEventListener('click',function(){card.classList.add('hidden');});});
  var commBtn=el('communityNavButton');
  if(commBtn)commBtn.addEventListener('click',function(){card.classList.add('hidden');});
 }
 card.querySelectorAll('[data-plus-tab]').forEach(function(b){
  b.onclick=function(){
   card.querySelectorAll('[data-plus-tab]').forEach(function(x){x.classList.toggle('active',x===b);});
   renderTab(b.dataset.plusTab);};});
 buildAdmin();
}
function showPlus(){
 ['discoveryCard','matchesCard','messagesCard','profileCard','adminCard','communityCard'].forEach(function(id){
  var n=el(id);if(n)n.classList.add('hidden');});
 el('domPlusCard').classList.remove('hidden');
 document.querySelectorAll('#appNav button').forEach(function(x){x.classList.remove('active');});
 var nb=el('domPlusNavButton');if(nb){nb.classList.add('active');nb.scrollIntoView({behavior:'smooth',block:'nearest',inline:'center'});}
 var active=document.querySelector('[data-plus-tab].active');
 renderTab(active?active.dataset.plusTab:'compat');
 window.scrollTo({top:0,behavior:'smooth'});
}
function renderTab(tab){
 var body=el('domPlusBody');if(!body)return;
 msg('',true);el('domPlusMsg').className='msg';
 if(!approved()){body.innerHTML='<div class="lockedBox">'+esc(tr('needApproved'))+'</div>';return;}
 body.innerHTML='<p class="small">…</p>';
 probe().then(function(ok){
  if(!ok){body.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'<br><code>supabase/phase12-differenciation-domvibe.sql</code></div>';return;}
  if(tab==='compat')renderCompat(body);
  else if(tab==='safety')renderSafety(body);
  else if(tab==='events')renderEvents(body);
  else renderChallenges(body);
 });
}
/* Compatibilité */
function renderCompat(body){
 body.innerHTML='<p class="small">'+esc(tr('compatIntro'))+'</p><div id="compatList"><p class="small">…</p></div>';
 rpc('list_domvibe_compatibility',{p_limit:30}).then(function(r){
  var box=el('compatList');if(!box)return;
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  box.innerHTML=(r.data||[]).map(function(m){
   var score=m.compatibility_percent;
   var reasons=(m.reasons||[]).map(function(x){return tr(x);}).join(' · ');
   return '<article class="adminCard"><h3>'+esc(m.pseudo)+', '+Number(m.age)+' · 📍 '+esc(m.city)
    +(m.is_match?' <span class="tag">'+tr('match')+'</span>':'')+'</h3>'
    +(score===null||score===undefined
      ? '<p class="small">'+esc(tr('discreet'))+'</p>'
      : '<div class="compatScore">'+Number(score)+' %</div><div class="compatBar"><i style="width:'+Number(score)+'%"></i></div><p><strong>'+esc(tr(m.compatibility_label))+'</strong></p>')
    +(reasons?'<p class="small">'+esc(reasons)+'</p>':'')
    +reportButtons(m.profile_id,m.pseudo)+'</article>';}).join('')
   ||'<div class="lockedBox">'+esc(tr('empty'))+'</div>';
  bindReportButtons(box,function(){renderCompat(body);});
 });
}
/* Sécurité */
function renderSafety(body){
 body.innerHTML='<p class="small">'+esc(tr('safetyIntro'))+'</p><div id="safetyBox"><p class="small">…</p></div>';
 Promise.all([rpc('my_safety_card'),rpc('list_match_safety_cards'),rpc('list_safety_checkins')])
 .then(function(results){
  var box=el('safetyBox');if(!box)return;
  var card=(results[0].data||[])[0]||{};
  matchCards=results[1].data||[];
  var checkins=results[2].data||[];
  if(results[0].error){box.innerHTML='<div class="lockedBox">'+esc(errText(results[0].error))+'</div>';return;}
  var start=new Date(Date.now()+3600000),end=new Date(Date.now()+3*3600000);
  box.innerHTML='<div class="subSection"><h3>🛡️ '+esc(tr('safety'))+'</h3>'
  +'<label>'+esc(tr('hardLimits'))+'</label><textarea id="safeHard" maxlength="800">'+esc(card.hard_limits||'')+'</textarea>'
  +'<label>'+esc(tr('softLimits'))+'</label><textarea id="safeSoft" maxlength="800">'+esc(card.soft_limits||'')+'</textarea>'
  +'<label>'+esc(tr('safeWord'))+'</label><input id="safeWord" maxlength="60" value="'+esc(card.safe_word||'')+'">'
  +'<label>'+esc(tr('safeSignal'))+'</label><input id="safeSignal" maxlength="160" value="'+esc(card.safe_signal||'')+'">'
  +'<label>'+esc(tr('aftercare'))+'</label><textarea id="safeAfter" maxlength="500">'+esc(card.aftercare||'')+'</textarea>'
  +'<label class="check"><input type="checkbox" id="safeShare"'+(card.share_with_matches?' checked':'')+'> '+esc(tr('shareMatches'))+'</label>'
  +'<button type="button" id="safeSave">'+esc(tr('save'))+'</button></div>'
  +'<div class="subSection"><h3>'+esc(tr('matchCards'))+'</h3><div id="matchSafety">'
  +(matchCards.map(function(m){
    var shared=m.hard_limits||m.soft_limits||m.safe_word||m.safe_signal||m.aftercare;
    return '<article class="adminCard"><h3>'+esc(m.pseudo)+'</h3>'
    +(shared?'<p><strong>'+esc(tr('hardLimits'))+' :</strong> '+esc(m.hard_limits||'—')+'</p>'
      +'<p><strong>'+esc(tr('softLimits'))+' :</strong> '+esc(m.soft_limits||'—')+'</p>'
      +'<p><strong>'+esc(tr('safeWord'))+' :</strong> '+esc(m.safe_word||'—')+'</p>'
      +'<p><strong>'+esc(tr('safeSignal'))+' :</strong> '+esc(m.safe_signal||'—')+'</p>'
      +'<p><strong>'+esc(tr('aftercare'))+' :</strong> '+esc(m.aftercare||'—')+'</p>'
      :'<p class="small">🔒</p>')
    +'<label class="check"><input type="checkbox" data-ack-limits="'+esc(m.profile_id)+'"'+(m.my_limits_read?' checked':'')+'> '+esc(tr('limitsRead'))+'</label>'
    +'<label class="check"><input type="checkbox" data-ack-word="'+esc(m.profile_id)+'"'+(m.my_safe_word_agreed?' checked':'')+'> '+esc(tr('safeAgreed'))+'</label>'
    +'<label class="check"><input type="checkbox" data-ack-checkin="'+esc(m.profile_id)+'"'+(m.my_checkin_agreed?' checked':'')+'> '+esc(tr('checkinAgreed'))+'</label>'
    +'<p class="small">'+esc(tr('theyConfirmed'))+' : '+(m.their_limits_read?'✅':'⬜')+' '+(m.their_safe_word_agreed?'✅':'⬜')+' '+(m.their_checkin_agreed?'✅':'⬜')+'</p>'
    +'<button type="button" data-ack-save="'+esc(m.profile_id)+'">'+esc(tr('save'))+'</button></article>';}).join('')
    ||'<div class="lockedBox">'+esc(tr('empty'))+'</div>')
  +'</div></div>'
  +'<div class="subSection"><h3>'+esc(tr('checkins'))+'</h3>'
  +'<label>'+esc(tr('checkinTitle'))+'</label><input id="ciTitle" maxlength="80">'
  +'<label>'+esc(tr('placeApprox'))+'</label><input id="ciPlace" maxlength="100">'
  +'<label>'+esc(tr('start'))+'</label><input type="datetime-local" id="ciStart" value="'+localInputValue(start)+'">'
  +'<label>'+esc(tr('end'))+'</label><input type="datetime-local" id="ciEnd" value="'+localInputValue(end)+'">'
  +'<label>'+esc(tr('withMatch'))+'</label><select id="ciMatch"><option value="">—</option>'
  +matchCards.map(function(m){return '<option value="'+esc(m.profile_id)+'">'+esc(m.pseudo)+'</option>';}).join('')+'</select>'
  +'<label class="check"><input type="checkbox" id="ciShare"> '+esc(tr('shareCheckin'))+'</label>'
  +'<label>'+esc(tr('note'))+'</label><textarea id="ciNote" maxlength="500"></textarea>'
  +'<button type="button" id="ciCreate">'+esc(tr('createCheckin'))+'</button>'
  +'<div id="ciList">'+checkins.map(function(ci){
    return '<article class="adminCard"><h3>'+esc(ci.title)+' · '+esc(tr(ci.checkin_status))+'</h3>'
    +'<p class="small">'+esc(fmtDate(ci.starts_at))+' → '+esc(fmtDate(ci.expected_end_at))
    +(ci.place_label?' · 📍 '+esc(ci.place_label):'')
    +(ci.match_pseudo?' · ❤️ '+esc(ci.match_pseudo):'')+'</p>'
    +(ci.is_overdue?'<p class="rules">'+esc(tr('overdue'))+'</p>':'')
    +(ci.note?'<p class="bio">'+esc(ci.note)+'</p>':'')
    +(ci.is_mine?'<div class="commActions">'
      +['active','completed','cancelled'].map(function(st){
        return '<button type="button" class="secondary" data-ci-status="'+esc(ci.checkin_id)+'" data-status="'+st+'">'+esc(tr(st))+'</button>';}).join('')
      +'</div>':'')+'</article>';}).join('')
  +'</div></div>';
  el('safeSave').onclick=function(){
   rpc('set_my_safety_card',{p_hard_limits:el('safeHard').value,p_soft_limits:el('safeSoft').value,
    p_safe_word:el('safeWord').value,p_safe_signal:el('safeSignal').value,
    p_aftercare:el('safeAfter').value,p_share_with_matches:el('safeShare').checked})
   .then(function(r){if(r.error)msg(errText(r.error),false);else msg(tr('saved'),true);});};
  box.querySelectorAll('[data-ack-save]').forEach(function(b){b.onclick=function(){
   var id=b.dataset.ackSave;
   rpc('set_safety_acknowledgement',{p_target_id:id,
    p_limits_read:box.querySelector('[data-ack-limits="'+id+'"]').checked,
    p_safe_word_agreed:box.querySelector('[data-ack-word="'+id+'"]').checked,
    p_checkin_agreed:box.querySelector('[data-ack-checkin="'+id+'"]').checked})
   .then(function(r){if(r.error)msg(errText(r.error),false);else msg(tr('saved'),true);});};});
  el('ciCreate').onclick=function(){
   var matchId=el('ciMatch').value||null;
   rpc('create_safety_checkin',{p_title:el('ciTitle').value,p_place_label:el('ciPlace').value,
    p_starts_at:new Date(el('ciStart').value).toISOString(),
    p_expected_end_at:new Date(el('ciEnd').value).toISOString(),
    p_match_id:matchId,p_share_with_match:el('ciShare').checked&&!!matchId,
    p_note:el('ciNote').value})
   .then(function(r){if(r.error)msg(errText(r.error),false);else{msg(tr('saved'),true);renderSafety(body);}});};
  box.querySelectorAll('[data-ci-status]').forEach(function(b){b.onclick=function(){
   rpc('update_safety_checkin_status',{p_checkin_id:b.dataset.ciStatus,p_status:b.dataset.status})
   .then(function(r){if(r.error)msg(errText(r.error),false);else renderSafety(body);});};});
 });
}
/* Événements VIP */
function eventStatusLabel(ev){
 if(ev.event_status==='pending')return tr('pendingMod');
 if(ev.event_status==='approved')return tr('approvedEvent');
 return tr(ev.event_status)||ev.event_status;
}
function renderEvents(body){
 body.innerHTML='<p class="small">'+esc(tr('eventsIntro'))+'</p><div id="eventsBox"><p class="small">…</p></div>';
 Promise.all([rpc('my_domvibe_event_eligibility'),rpc('list_domvibe_events',{p_limit:50})])
 .then(function(results){
  var box=el('eventsBox');if(!box)return;
  eligibility=(results[0].data||[])[0]||{is_vip:false,has_approved_public_photo:false,can_organize:false,can_register:false};
  var events=results[1].data||[];
  if(results[1].error){box.innerHTML='<div class="lockedBox">'+esc(errText(results[1].error))+'</div>';return;}
  var start=new Date(Date.now()+86400000),end=new Date(Date.now()+90000000);
  var canOrganize=!!eligibility.can_organize;
  box.innerHTML=(!eligibility.has_approved_public_photo?'<div class="lockedBox">'+esc(tr('photoRequired'))+'</div>':'')
  +(!eligibility.is_vip?'<div class="lockedBox">'+esc(tr('vipOnly'))+'</div>':'')
  +'<div class="subSection"><h3>'+esc(tr('organize'))+'</h3>'
  +'<label>'+esc(tr('eventTitle'))+'</label><input id="evTitle" maxlength="90"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('description'))+'</label><textarea id="evDesc" maxlength="1200"'+(canOrganize?'':' disabled')+'></textarea>'
  +'<label>'+esc(tr('category'))+'</label><select id="evCategory"'+(canOrganize?'':' disabled')+'>'
  +['soiree','rencontre','atelier','communaute','premium','autre'].map(function(c){
    return '<option value="'+c+'">'+c+'</option>';}).join('')+'</select>'
  +'<label>'+esc(tr('city'))+'</label><input id="evCity" maxlength="80"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('neighborhood'))+'</label><input id="evNeighborhood" maxlength="100"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('venue'))+'</label><input id="evVenue" maxlength="100"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('exactAddress'))+'</label><input id="evAddress" maxlength="240" autocomplete="off"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('start'))+'</label><input type="datetime-local" id="evStart" value="'+localInputValue(start)+'"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('end'))+'</label><input type="datetime-local" id="evEnd" value="'+localInputValue(end)+'"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('capacity'))+'</label><input type="number" id="evCapacity" min="2" max="500" value="30"'+(canOrganize?'':' disabled')+'>'
  +'<label>'+esc(tr('rules'))+'</label><textarea id="evRules" maxlength="800" placeholder="18+ · Consentement · Limites · Mot de sécurité"'+(canOrganize?'':' disabled')+'></textarea>'
  +'<button type="button" id="evPropose"'+(canOrganize?'':' disabled')+'>'+esc(tr('propose'))+'</button></div>'
  +'<div id="eventList">'+events.map(function(ev){
    var rsvp=ev.my_rsvp||'';
    var action='';
    if(!ev.is_mine&&ev.event_status==='approved'){
      if(rsvp==='pending')action='<p><strong>'+esc(tr('pendingGuest'))+'</strong></p>'
        +'<button type="button" class="secondary" data-ev-cancel-rsvp="'+esc(ev.event_id)+'">'+esc(tr('cancelRsvp'))+'</button>';
      else if(rsvp==='approved'||rsvp==='going')action='<p><strong>'+esc(tr('approvedGuest'))+'</strong></p>'
        +'<button type="button" class="secondary" data-ev-cancel-rsvp="'+esc(ev.event_id)+'">'+esc(tr('cancelRsvp'))+'</button>';
      else if(rsvp==='rejected')action='<p><strong>'+esc(tr('rejectedGuest'))+'</strong></p>';
      else action='<button type="button" data-ev-register="'+esc(ev.event_id)+'"'
        +(eligibility.can_register?'':' disabled')+'>'+esc(tr('register'))+'</button>'
        +(!eligibility.can_register?'<p class="small">'+esc(tr('photoRequired'))+'</p>':'');
    }
    return '<article class="adminCard">'
    +(ev.organizer_photo_path?'<img class="plusPhoto" data-plus-photo="'+esc(ev.organizer_photo_path)+'" alt="">':'')
    +'<h3>🎭 '+esc(ev.title)+'</h3><p class="small">'+esc(eventStatusLabel(ev))+' · '
    +esc(tr('organizer'))+' : '+esc(ev.organizer_pseudo)+'</p>'
    +'<p>📅 '+esc(fmtDate(ev.starts_at))+' → '+esc(fmtDate(ev.ends_at))+'</p>'
    +'<p>📍 '+esc(ev.city)+(ev.neighborhood?' · '+esc(ev.neighborhood):'')
    +(ev.venue_label?' · '+esc(ev.venue_label):'')+'</p>'
    +(ev.exact_address?'<p><strong>'+esc(tr('exactAddress'))+' :</strong> '+esc(ev.exact_address)+'</p>':'')
    +'<p>👥 '+Number(ev.going_count)+'/'+Number(ev.capacity)+' · '+Number(ev.places_left)+' '+esc(tr('places'))+'</p>'
    +(ev.description?'<p class="bio">'+esc(ev.description)+'</p>':'')
    +(ev.rules_text?'<p class="small">🛡️ '+esc(ev.rules_text)+'</p>':'')
    +action
    +(ev.is_mine?'<div class="commActions"><button type="button" class="secondary" data-ev-registrations="'+esc(ev.event_id)+'">'
      +esc(tr('registrations'))+(Number(ev.pending_count)?' ('+Number(ev.pending_count)+')':'')+'</button>'
      +'<button type="button" class="dangerGhost" data-ev-cancel="'+esc(ev.event_id)+'">'+esc(tr('cancelEvent'))+'</button></div>'
      +'<div id="regs-'+esc(ev.event_id)+'"></div>'
      :'<div class="commActions"><button type="button" class="secondary" data-ev-report="'+esc(ev.event_id)+'" data-organizer="'+esc(ev.organizer_id)+'" data-pseudo="'+esc(ev.organizer_pseudo)+'">'+esc(tr('report'))+'</button>'
      +'<button type="button" class="dangerGhost" data-ev-escort="'+esc(ev.event_id)+'" data-organizer="'+esc(ev.organizer_id)+'" data-pseudo="'+esc(ev.organizer_pseudo)+'">'+esc(tr('escort'))+'</button></div>')
    +'</article>';}).join('')
  ||'<div class="lockedBox">'+esc(tr('empty'))+'</div>'
  +'</div>';
  hydratePlusPhotos(box);
  if(canOrganize)el('evPropose').onclick=function(){
   rpc('propose_domvibe_event',{p_title:el('evTitle').value,p_description:el('evDesc').value,
    p_category:el('evCategory').value,p_city:el('evCity').value,
    p_neighborhood:el('evNeighborhood').value,p_venue_label:el('evVenue').value,
    p_exact_address:el('evAddress').value,
    p_starts_at:new Date(el('evStart').value).toISOString(),
    p_ends_at:new Date(el('evEnd').value).toISOString(),
    p_capacity:Number(el('evCapacity').value)||30,p_rules_text:el('evRules').value})
   .then(function(r){if(r.error)msg(errText(r.error),false);else{msg(tr('pendingMod'),true);renderEvents(body);}});};
  box.querySelectorAll('[data-ev-register]').forEach(function(b){b.onclick=function(){
   rpc('set_domvibe_event_rsvp',{p_event_id:b.dataset.evRegister,p_going:true})
   .then(function(r){if(r.error)msg(errText(r.error),false);else{msg(tr('pendingGuest'),true);renderEvents(body);}});};});
  box.querySelectorAll('[data-ev-cancel-rsvp]').forEach(function(b){b.onclick=function(){
   rpc('set_domvibe_event_rsvp',{p_event_id:b.dataset.evCancelRsvp,p_going:false})
   .then(function(r){if(r.error)msg(errText(r.error),false);else renderEvents(body);});};});
  box.querySelectorAll('[data-ev-cancel]').forEach(function(b){b.onclick=function(){
   if(!confirm(tr('cancelEvent')+' ?'))return;
   rpc('cancel_my_domvibe_event',{p_event_id:b.dataset.evCancel})
   .then(function(r){if(r.error)msg(errText(r.error),false);else renderEvents(body);});};});
  box.querySelectorAll('[data-ev-registrations]').forEach(function(b){b.onclick=function(){
   loadRegistrations(b.dataset.evRegistrations,body);};});
  box.querySelectorAll('[data-ev-report],[data-ev-escort]').forEach(function(b){b.onclick=function(){
   var escort=b.hasAttribute('data-ev-escort');
   var eventId=escort?b.dataset.evEscort:b.dataset.evReport;
   rpc('report_domvibe_event',{p_event_id:eventId,
    p_reason:escort?'prostitution-escorte':'autre',p_detail:''})
   .then(function(r){
    if(r.error){msg(errText(r.error),false);return;}
    msg(tr('saved'),true);
    if(escort&&typeof openReport==='function')
      openReport({profile_id:b.dataset.organizer,pseudo:b.dataset.pseudo},'domPlusMsg','prostitution-escorte');
    renderEvents(body);});};});
 });
}
function hydratePlusPhotos(root){
 root.querySelectorAll('[data-plus-photo]').forEach(function(img){
  photoUrl(img.dataset.plusPhoto).then(function(url){
   if(url)img.src=url;else img.remove();});});
}
function loadRegistrations(eventId,body){
 var box=el('regs-'+eventId);if(!box)return;
 box.innerHTML='<p class="small">…</p>';
 rpc('list_my_event_registrations',{p_event_id:eventId}).then(function(r){
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  box.innerHTML=(r.data||[]).map(function(g){
   return '<article class="plusCard">'
   +(g.public_photo_path?'<img class="plusPhoto" data-plus-photo="'+esc(g.public_photo_path)+'" alt="">':'')
   +'<h4>'+esc(g.pseudo)+', '+Number(g.age)+' · 📍 '+esc(g.city)+'</h4>'
   +'<p class="small">'+esc(g.rsvp_status==='pending'?tr('pendingGuest'):
      g.rsvp_status==='rejected'?tr('rejectedGuest'):tr('approvedGuest'))+'</p>'
   +'<div class="commActions"><button type="button" data-reg-approve="'+esc(g.member_id)+'">'+esc(tr('approve'))+'</button>'
   +'<button type="button" class="dangerGhost" data-reg-reject="'+esc(g.member_id)+'">'+esc(tr('reject'))+'</button></div></article>';}).join('')
   ||'<div class="lockedBox">'+esc(tr('empty'))+'</div>';
  hydratePlusPhotos(box);
  box.querySelectorAll('[data-reg-approve],[data-reg-reject]').forEach(function(b){b.onclick=function(){
   var approve=b.hasAttribute('data-reg-approve');
   rpc('review_domvibe_event_registration',{p_event_id:eventId,
    p_member_id:approve?b.dataset.regApprove:b.dataset.regReject,
    p_decision:approve?'approved':'rejected'})
   .then(function(x){if(x.error)msg(errText(x.error),false);else{msg(tr('saved'),true);renderEvents(body);}});};});
 });
}
/* Défis */
function renderChallenges(body){
 body.innerHTML='<p class="small">'+esc(tr('challengesIntro'))+'</p><div id="challengeBox"><p class="small">…</p></div>';
 rpc('refresh_my_domvibe_badges').then(function(r){
  var box=el('challengeBox');if(!box)return;
  if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
  var rows=r.data||[],total=rows.length?Number(rows[0].total_points)||0:0;
  var visible=rows.length&&rows[0].badges_visible;
  var first=rows[0]||{},rewardReady=first.reward_granted!==undefined;
  var doneCount=Number(first.completed_count)||0,totalCount=Number(first.total_count)||rows.length;
  var rewardLogo='<img class="rewardLogo" src="./icon.svg" alt="DomVibe">';
  var rewardHead='<div>'+rewardLogo+'</div><div><div class="rewardWordmark">Dom<b>Vibe</b></div>';
  var rewardHtml='';
  if(!rewardReady){
   rewardHtml='<div class="rewardBanner">'+rewardHead+'<strong>'+esc(tr('rewardTitle'))+'</strong><p class="small">'+esc(tr('rewardPending'))+'</p></div></div>';
  }else if(first.reward_granted){
   rewardHtml='<div class="rewardBanner">'+rewardHead+'<strong>'+esc(tr(first.reward_granted_now?'rewardGrantedNow':'rewardGranted'))+'</strong>'
    +'<div><span class="rewardBadge"><img src="./icon.svg" alt="DomVibe">DomVibe VIP</span></div>'
    +(first.reward_premium_until?'<p class="small">👑 '+esc(tr('rewardUntil'))+' '+esc(fmtDate(first.reward_premium_until))+'</p>':'')+'</div></div>';
   if(first.reward_granted_now)msg('👑 DomVibe — '+tr('rewardGrantedNow'),true);
  }else{
   rewardHtml='<div class="rewardBanner">'+rewardHead+'<strong>'+esc(tr('rewardTitle'))+'</strong><p class="small">'
    +esc(tr('rewardProgress').replace('{done}',doneCount).replace('{total}',totalCount))+'</p></div></div>';
  }
  box.innerHTML='<p><strong>🏆 '+total+' '+esc(tr('points'))+'</strong></p>'+rewardHtml
  +'<label class="check"><input type="checkbox" id="badgeVisible"'+(visible?' checked':'')+'> '+esc(tr('showBadges'))+'</label>'
  +'<div class="plusGrid">'+rows.map(function(c){
    var title=lang()==='fr'?c.title_fr:c.title_en;
    var desc=lang()==='fr'?c.description_fr:c.description_en;
    return '<article class="plusCard"><h3>'+esc(c.icon)+' '+esc(title)+'</h3>'
    +'<p class="small">'+esc(desc)+'</p><p><strong>'+Number(c.points)+' '+esc(tr('points'))+'</strong></p>'
    +(c.is_done?'<p>'+esc(tr('doneBadge'))+'</p>':'<p class="small">⬜</p>')+'</article>';}).join('')
  +'</div>';
  el('badgeVisible').onchange=function(){
   rpc('set_my_badge_visibility',{p_visible:this.checked})
   .then(function(x){if(x.error)msg(errText(x.error),false);else msg(tr('saved'),true);});};
 });
}
/* Admin */
var adminPlusLoaded=false;
function buildAdmin(){
 var content=el('adminContent');if(!content||el('adminDomEvents'))return;
 var wrap=document.createElement('div');wrap.setAttribute('data-no-i18n','');
 wrap.innerHTML='<div class="subSection"><h3>'+esc(tr('adminEvents'))+'</h3><div id="adminDomEvents"></div></div>'
 +'<div class="subSection"><h3>'+esc(tr('adminReports'))+'</h3><div id="adminDomEventReports"></div></div>';
 content.appendChild(wrap);
 var refresh=el('refreshAdmin');
 if(refresh)refresh.addEventListener('click',function(){adminPlusLoaded=false;loadAdminPlus();});
}
function loadAdminPlus(){
 if(typeof isTeamMember!=='function'||!isTeamMember())return;
 probe().then(function(ok){
  var box=el('adminDomEvents'),rep=el('adminDomEventReports');if(!box)return;
  if(!ok){box.innerHTML='<div class="lockedBox">'+esc(tr('notReady'))+'</div>';
   if(rep)rep.innerHTML='';return;}
  rpc('admin_list_pending_domvibe_events',{p_limit:50}).then(function(r){
   if(r.error){box.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
   box.innerHTML=(r.data||[]).map(function(ev){
    return '<article class="adminCard"><h3>🎭 '+esc(ev.title)+' · '+esc(ev.organizer_pseudo)+'</h3>'
    +'<p>📅 '+esc(fmtDate(ev.starts_at))+' → '+esc(fmtDate(ev.ends_at))+'</p>'
    +'<p>📍 '+esc(ev.city)+(ev.neighborhood?' · '+esc(ev.neighborhood):'')
    +(ev.venue_label?' · '+esc(ev.venue_label):'')+'</p>'
    +'<p><strong>'+esc(tr('exactAddress'))+' :</strong> '+esc(ev.exact_address||'')+'</p>'
    +'<p>👥 '+Number(ev.capacity)+'</p>'
    +(ev.description?'<p class="bio">'+esc(ev.description)+'</p>':'')
    +(ev.rules_text?'<p class="small">🛡️ '+esc(ev.rules_text)+'</p>':'')
    +'<div class="commActions"><button type="button" data-admin-ev="'+esc(ev.event_id)+'" data-decision="approved">'+esc(tr('approve'))+'</button>'
    +'<button type="button" class="dangerGhost" data-admin-ev="'+esc(ev.event_id)+'" data-decision="rejected">'+esc(tr('reject'))+'</button>'
    +'<button type="button" class="secondary" data-admin-ev="'+esc(ev.event_id)+'" data-decision="hidden">🙈</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   box.querySelectorAll('[data-admin-ev]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_domvibe_event',{p_event_id:b.dataset.adminEv,
     p_decision:b.dataset.decision,p_note:''})
    .then(function(x){if(x.error)msg(errText(x.error),false);else loadAdminPlus();});};});
  });
  rpc('admin_list_domvibe_event_reports',{p_limit:50}).then(function(r){
   if(!rep)return;
   if(r.error){rep.innerHTML='<div class="lockedBox">'+esc(errText(r.error))+'</div>';return;}
   rep.innerHTML=(r.data||[]).map(function(x){
    return '<article class="adminCard"><h3>🚨 '+esc(x.reason)+' · '+esc(x.event_title)
    +' · '+esc(x.organizer_pseudo)+'</h3>'
    +(x.detail?'<p class="bio">'+esc(x.detail)+'</p>':'')
    +'<div class="commActions"><button type="button" data-admin-evrep="'+esc(x.report_id)+'" data-decision="resolved">✅</button>'
    +'<button type="button" class="secondary" data-admin-evrep="'+esc(x.report_id)+'" data-decision="dismissed">↩️</button></div></article>';}).join('')
    ||'<div class="lockedBox">🎉 0</div>';
   rep.querySelectorAll('[data-admin-evrep]').forEach(function(b){b.onclick=function(){
    rpc('admin_review_domvibe_event_report',{p_report_id:b.dataset.adminEvrep,
     p_decision:b.dataset.decision,p_note:''})
    .then(function(y){if(y.error)msg(errText(y.error),false);else loadAdminPlus();});};});
  });
 });
}
function init(){
 buildUI();
 setInterval(function(){
  var loggedIn=!!(typeof currentUser!=='undefined'&&currentUser);
  var nb=el('domPlusNavButton');
  if(nb)nb.classList.toggle('hidden',!loggedIn);
  if(!loggedIn){var c=el('domPlusCard');if(c)c.classList.add('hidden');}
  var adminCard=el('adminCard');
  if(adminCard&&!adminCard.classList.contains('hidden')&&!adminPlusLoaded){
   adminPlusLoaded=true;loadAdminPlus();}
  if(adminCard&&adminCard.classList.contains('hidden'))adminPlusLoaded=false;
 },1500);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init);
else init();
})();

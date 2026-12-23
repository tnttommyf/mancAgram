import 'package:material_ui/material_ui.dart';

const languages = {
  'en_GB': 'British English',
  'en_US': 'American English',
  'de': 'Deutsch',
  'fr': 'Français',
  'es': 'Español',
  'it': 'Italiano',
  'pt_PT': 'Português',
  'pt_BR': 'Português do Brasil',
  'nl': 'Nederlands',
  'pl': 'Polski',
  'tr': 'Türkçe',
  'uk': 'Українська',
  'ru': 'Русский',
  'el': 'Ελληνικά',
  'ro': 'Română',
  'sv': 'Svenska',
  'ar': 'العربية',
  'hi': 'हिन्दी',
  'ja': '日本語',
  'ko': '한국어',
};
Locale appLocale(String key) {
  if (key == 'en') return const Locale('en', 'GB');
  final parts = key.split('_');
  return Locale(parts.first, parts.length == 2 ? parts.last : null);
}

const labels = {
  'base': 'Chats|Contacts|Settings|My profile|Language|Designs|Search|Message|Send|All|Private|Saved|Archived|New chat|New group|New channel|New secret chat|New contact|Groups|Notifications & sounds|Privacy|Quick reactions|Move|Mark all as read|Write message|Retry|Stories|Profile|Background|Members',
  'fr': 'Discussions|Contacts|Réglages|Mon profil|Langue|Thèmes|Rechercher|Message|Envoyer|Tous|Privés|Enregistrés|Archives|Nouvelle discussion|Nouveau groupe|Nouveau canal|Nouvelle discussion secrète|Nouveau contact|Groupes|Notifications et sons|Confidentialité|Réactions rapides|Déplacer|Tout marquer comme lu|Écrire un message|Réessayer|Stories|Profil|Arrière-plan|Membres',
  'es': 'Chats|Contactos|Ajustes|Mi perfil|Idioma|Diseños|Buscar|Mensaje|Enviar|Todos|Privados|Guardados|Archivados|Nuevo chat|Nuevo grupo|Nuevo canal|Nuevo chat secreto|Nuevo contacto|Grupos|Notificaciones y sonidos|Privacidad|Reacciones rápidas|Mover|Marcar todo como leído|Escribir mensaje|Reintentar|Historias|Perfil|Fondo|Miembros',
  'it': 'Chat|Contatti|Impostazioni|Il mio profilo|Lingua|Temi|Cerca|Messaggio|Invia|Tutti|Privati|Salvati|Archiviati|Nuova chat|Nuovo gruppo|Nuovo canale|Nuova chat segreta|Nuovo contatto|Gruppi|Notifiche e suoni|Privacy|Reazioni rapide|Sposta|Segna tutto come letto|Scrivi messaggio|Riprova|Storie|Profilo|Sfondo|Membri',
  'pt': 'Conversas|Contactos|Definições|O meu perfil|Idioma|Temas|Pesquisar|Mensagem|Enviar|Tudo|Privadas|Guardadas|Arquivadas|Nova conversa|Novo grupo|Novo canal|Nova conversa secreta|Novo contacto|Grupos|Notificações e sons|Privacidade|Reações rápidas|Mover|Marcar tudo como lido|Escrever mensagem|Tentar novamente|Histórias|Perfil|Fundo|Membros',
  'pt_BR': 'Conversas|Contatos|Configurações|Meu perfil|Idioma|Temas|Buscar|Mensagem|Enviar|Todas|Privadas|Salvas|Arquivadas|Nova conversa|Novo grupo|Novo canal|Novo chat secreto|Novo contato|Grupos|Notificações e sons|Privacidade|Reações rápidas|Mover|Marcar tudo como lido|Escrever mensagem|Tentar novamente|Stories|Perfil|Fundo|Membros',
  'nl': 'Chats|Contacten|Instellingen|Mijn profiel|Taal|Thema’s|Zoeken|Bericht|Verzenden|Alle|Privé|Opgeslagen|Archief|Nieuwe chat|Nieuwe groep|Nieuw kanaal|Nieuwe geheime chat|Nieuw contact|Groepen|Meldingen en geluiden|Privacy|Snelle reacties|Verplaatsen|Alles als gelezen markeren|Bericht schrijven|Opnieuw|Verhalen|Profiel|Achtergrond|Leden',
  'pl': 'Czaty|Kontakty|Ustawienia|Mój profil|Język|Motywy|Szukaj|Wiadomość|Wyślij|Wszystkie|Prywatne|Zapisane|Archiwum|Nowy czat|Nowa grupa|Nowy kanał|Nowy tajny czat|Nowy kontakt|Grupy|Powiadomienia i dźwięki|Prywatność|Szybkie reakcje|Przenieś|Oznacz wszystko jako przeczytane|Napisz wiadomość|Ponów|Relacje|Profil|Tło|Członkowie',
  'tr': 'Sohbetler|Kişiler|Ayarlar|Profilim|Dil|Temalar|Ara|Mesaj|Gönder|Tümü|Özel|Kaydedilenler|Arşiv|Yeni sohbet|Yeni grup|Yeni kanal|Yeni gizli sohbet|Yeni kişi|Gruplar|Bildirimler ve sesler|Gizlilik|Hızlı tepkiler|Taşı|Tümünü okundu işaretle|Mesaj yaz|Tekrar dene|Hikâyeler|Profil|Arka plan|Üyeler',
  'uk': 'Чати|Контакти|Налаштування|Мій профіль|Мова|Теми|Пошук|Повідомлення|Надіслати|Усі|Приватні|Збережені|Архів|Новий чат|Нова група|Новий канал|Новий секретний чат|Новий контакт|Групи|Сповіщення та звуки|Приватність|Швидкі реакції|Перемістити|Прочитати все|Написати повідомлення|Повторити|Історії|Профіль|Тло|Учасники',
  'ru': 'Чаты|Контакты|Настройки|Мой профиль|Язык|Темы|Поиск|Сообщение|Отправить|Все|Личные|Избранное|Архив|Новый чат|Новая группа|Новый канал|Новый секретный чат|Новый контакт|Группы|Уведомления и звуки|Конфиденциальность|Быстрые реакции|Переместить|Отметить всё прочитанным|Написать сообщение|Повторить|Истории|Профиль|Фон|Участники',
  'el': 'Συνομιλίες|Επαφές|Ρυθμίσεις|Το προφίλ μου|Γλώσσα|Θέματα|Αναζήτηση|Μήνυμα|Αποστολή|Όλα|Προσωπικά|Αποθηκευμένα|Αρχείο|Νέα συνομιλία|Νέα ομάδα|Νέο κανάλι|Νέα μυστική συνομιλία|Νέα επαφή|Ομάδες|Ειδοποιήσεις και ήχοι|Απόρρητο|Γρήγορες αντιδράσεις|Μετακίνηση|Όλα ως αναγνωσμένα|Γράψε μήνυμα|Ξανά|Ιστορίες|Προφίλ|Φόντο|Μέλη',
  'ro': 'Conversații|Contacte|Setări|Profilul meu|Limbă|Teme|Caută|Mesaj|Trimite|Toate|Private|Salvate|Arhivă|Conversație nouă|Grup nou|Canal nou|Conversație secretă nouă|Contact nou|Grupuri|Notificări și sunete|Confidențialitate|Reacții rapide|Mută|Marchează tot ca citit|Scrie mesaj|Reîncearcă|Povești|Profil|Fundal|Membri',
  'sv': 'Chattar|Kontakter|Inställningar|Min profil|Språk|Teman|Sök|Meddelande|Skicka|Alla|Privata|Sparade|Arkiv|Ny chatt|Ny grupp|Ny kanal|Ny hemlig chatt|Ny kontakt|Grupper|Aviseringar och ljud|Integritet|Snabbreaktioner|Flytta|Markera alla som lästa|Skriv meddelande|Försök igen|Händelser|Profil|Bakgrund|Medlemmar',
  'ar': 'الدردشات|جهات الاتصال|الإعدادات|ملفي الشخصي|اللغة|التصاميم|بحث|رسالة|إرسال|الكل|خاص|المحفوظات|الأرشيف|دردشة جديدة|مجموعة جديدة|قناة جديدة|دردشة سرية جديدة|جهة اتصال جديدة|المجموعات|الإشعارات والأصوات|الخصوصية|التفاعلات السريعة|نقل|تحديد الكل كمقروء|كتابة رسالة|إعادة المحاولة|القصص|الملف الشخصي|الخلفية|الأعضاء',
  'hi': 'चैट|संपर्क|सेटिंग्स|मेरी प्रोफ़ाइल|भाषा|थीम|खोजें|संदेश|भेजें|सभी|निजी|सहेजे गए|संग्रह|नई चैट|नया समूह|नया चैनल|नई गुप्त चैट|नया संपर्क|समूह|सूचनाएँ और ध्वनि|गोपनीयता|त्वरित प्रतिक्रियाएँ|स्थान बदलें|सभी पढ़े हुए चिह्नित करें|संदेश लिखें|फिर कोशिश करें|स्टोरी|प्रोफ़ाइल|पृष्ठभूमि|सदस्य',
  'ja': 'チャット|連絡先|設定|マイプロフィール|言語|テーマ|検索|メッセージ|送信|すべて|個人|保存済み|アーカイブ|新規チャット|新規グループ|新規チャンネル|新規シークレットチャット|新規連絡先|グループ|通知とサウンド|プライバシー|クイックリアクション|移動|すべて既読にする|メッセージを書く|再試行|ストーリー|プロフィール|背景|メンバー',
  'ko': '채팅|연락처|설정|내 프로필|언어|테마|검색|메시지|보내기|전체|개인|저장됨|보관함|새 채팅|새 그룹|새 채널|새 비밀 채팅|새 연락처|그룹|알림 및 소리|개인정보|빠른 반응|이동|모두 읽음으로 표시|메시지 쓰기|다시 시도|스토리|프로필|배경|멤버',
};
final _keys = labels['base']!.toLowerCase().split('|');
final _table = labels.map(
  (k, v) => MapEntry(k, Map.fromIterables(_keys, v.split('|'))),
);
String localized(BuildContext c, String de, String en) {
  final l = Localizations.localeOf(c);
  if (l.languageCode == 'de') return de;
  if (l.languageCode == 'en') return en;
  final key = en.toLowerCase().replaceAll(' and ', ' & ');
  final local = (_table[l.toString()] ?? _table[l.languageCode])?[key];
  if (local != null) return local;
  final m = MaterialLocalizations.of(c);
  return switch (key) {
    'cancel' => m.cancelButtonLabel,
    'ok' => m.okButtonLabel,
    'close' => m.closeButtonLabel,
    'back' => m.backButtonTooltip,
    'copy' => m.copyButtonLabel,
    'paste' => m.pasteButtonLabel,
    'save' => m.saveButtonLabel,
    'delete' => m.deleteButtonTooltip,
    'select all' => m.selectAllButtonLabel,
    _ => en,
  };
}

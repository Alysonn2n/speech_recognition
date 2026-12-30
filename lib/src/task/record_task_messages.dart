const languageDataKey = 'record_task_language';
const defaultLanguage = 'en';

abstract final class RecordTaskMessage {
  static const typeKey = 'type';
  static const valueKey = 'value';
  static const transcriptionType = 'transcription';
  static const errorType = 'error';

  static Map<String, String> transcription(String text) => {
    typeKey: transcriptionType,
    valueKey: text,
  };

  static Map<String, String> error(Object error) => {
    typeKey: errorType,
    valueKey: '$error',
  };
}

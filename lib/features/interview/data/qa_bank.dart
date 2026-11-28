import 'qa_core.dart';
import 'qa_models.dart';
import 'qa_ops.dart';

export 'qa_models.dart';

/// The full interview Q&A bank (64 questions, 16 per category).
const List<InterviewQuestion> qaBank = [...qaCore, ...qaOps];

InterviewQuestion? questionById(String id) {
  for (final q in qaBank) {
    if (q.id == id) return q;
  }
  return null;
}

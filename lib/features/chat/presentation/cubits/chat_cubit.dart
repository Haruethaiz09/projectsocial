// lib/features/chat/presentation/cubits/chat_cubit.dart
import 'package:bloc/bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../chat/data/firebase_chat_repo.dart';
import '../../domain/entities/message.dart';

class ChatState {
  final List<ChatMessage> messages;
  const ChatState({this.messages = const []});
}

class ChatCubit extends Cubit<ChatState> {
  final FirebaseChatRepo repo;
  ChatCubit({required this.repo}) : super(const ChatState());

  Stream<List<ChatMessage>> bindMessages(String convoId) {
    return repo.streamMessages(convoId);
  }

  Future<void> sendText({
    required String convoId,
    required String senderId,
    required String text,
    List<String>? participantsIfNew,
  }) =>
      repo.sendText(
        convoId: convoId,
        senderId: senderId,
        text: text,
        participantsIfNew: participantsIfNew,
      );

  Future<void> sendVideo({
    required String convoId,
    required String senderId,
    required XFile pickedVideo,
    List<String>? participantsIfNew,
  }) =>
      repo.sendVideo(
        convoId: convoId,
        senderId: senderId,
        pickedVideo: pickedVideo,
        participantsIfNew: participantsIfNew,
      );
}

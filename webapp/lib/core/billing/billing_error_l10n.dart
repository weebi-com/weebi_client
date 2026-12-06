import 'package:grpc/grpc.dart' show GrpcError, StatusCode;
import 'package:web_admin/generated/l10n.dart';

/// Maps a billing [GrpcError] to a user-facing localized message.
String billingGrpcErrorMessage(
  GrpcError error,
  Lang lang, {
  bool isAction = false,
}) {
  if (error.code == StatusCode.permissionDenied) {
    return isAction ? lang.billingActionNotPermitted : lang.billingNoAccess;
  }
  final msg = error.message?.trim() ?? '';
  if (msg.isNotEmpty) return msg;
  return lang.firmErrorUnexpected;
}

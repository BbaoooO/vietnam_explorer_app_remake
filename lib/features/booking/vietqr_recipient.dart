class VietQrRecipient {
  const VietQrRecipient({required this.bankId, required this.accountNo});

  const VietQrRecipient.fromEnvironment()
    : bankId = const String.fromEnvironment('VIETQR_BANK_ID'),
      accountNo = const String.fromEnvironment('VIETQR_ACCOUNT_NO');

  final String bankId;
  final String accountNo;

  Uri? qrImage({required int amountVnd, required String bookingReference}) {
    if (!RegExp(r'^[A-Za-z0-9]{2,20}$').hasMatch(bankId) ||
        !RegExp(r'^[A-Za-z0-9]{1,19}$').hasMatch(accountNo) ||
        amountVnd < 1 ||
        amountVnd > 9999999999999 ||
        !RegExp(r'^VE-[A-F0-9]{16}$').hasMatch(bookingReference)) {
      return null;
    }

    return Uri.https('img.vietqr.io', '/image/$bankId-$accountNo-compact.svg', {
      'amount': amountVnd.toString(),
      'addInfo': bookingReference.replaceAll('-', ''),
    });
  }
}

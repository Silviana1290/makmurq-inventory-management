enum PaymentMethod { tunai, kredit }

extension PaymentMethodX on PaymentMethod {
  String get db => name;
  String get label => this == PaymentMethod.tunai ? 'TUNAI' : 'KREDIT';
  static PaymentMethod fromDb(String v) =>
      v == 'kredit' ? PaymentMethod.kredit : PaymentMethod.tunai;
}

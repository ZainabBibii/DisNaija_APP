class PaymentConfig {
  static final Map<String, dynamic> _gateways = {};

  static void setGateways(List<dynamic> list) {
    _gateways.clear();

    for (var g in list) {
      _gateways[g["gateway"].toLowerCase()] = g;
    }
  }

  static Map<String, dynamic>? getGateway(String name) {
    return _gateways[name.toLowerCase()];
  }

  static bool hasGateway(String name) {
    return _gateways.containsKey(name.toLowerCase());
  }
}
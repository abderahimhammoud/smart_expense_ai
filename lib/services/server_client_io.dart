import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client serverClient() {
  const certificate = String.fromEnvironment('LAN_CERT');
  if (certificate.isEmpty) return http.Client();
  final trust = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(base64Decode(certificate));
  return IOClient(HttpClient(context: trust));
}

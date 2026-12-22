import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'network_failure_stub.dart'
    if (dart.library.io) 'network_failure_io.dart'
    as platform;

bool isNetworkFailure(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    error is AuthRetryableFetchException ||
    platform.isPlatformNetworkFailure(error);

import 'dart:io';

bool isPlatformNetworkFailure(Object error) => error is SocketException;

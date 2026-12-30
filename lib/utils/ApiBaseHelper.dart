import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';

import 'constant.dart';
import 'test_otp.dart';

String token =
    """eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9.eyJpYXQiOjE2NDQzMjQ4NzQsImlzcyI6ImVLYXJ0IiwiZXhwIjoxNjQ0MzI2Njc0LCJzdWIiOiJlS2FydCBBdXRoZW50aWNhdGlvbiJ9.nTlLPjNNJIQJaoCw8CSJKbC51AM-Qgm2mnlZAy1Dozc""";
Map<String, String> get headers => {
      'Cookie': 'ci_session=3a2ad9ed3b163b1b2873213952605317b83816b3',
    };

class ApiException implements Exception {
  ApiException(this.errorMessage);

  String errorMessage;

  @override
  String toString() {
    return errorMessage;
  }
}

class ApiBaseHelper {
  /// When no usable answer came from the server the map also holds
  /// "network_error": true, so callers can tell it from a server refusal.
  Future<dynamic> postAPICall(Uri url, var param) async {
    var responseJson;
    try {
      // A null value would make the http package throw.
      final body = param is Map
          ? {
              for (final e in param.entries)
                if (e.value != null) e.key.toString(): e.value.toString()
            }
          : param;
      final response = await post(url, body: body, headers: {
        'Accept': 'application/json',
      }).timeout(Duration(seconds: timeOut));
      responseJson = _response(response);
    } on SocketException {
      return {
        "status": false,
        "network_error": true,
        "message": "No Internet Connection"
      };
    } on TimeoutException {
      return {
        "status": false,
        "network_error": true,
        "message": "Something went wrong, try again later"
      };
    } on Exception {
      return {
        "status": false,
        "network_error": true,
        "message": "Something went wrong"
      };
    }
    return responseJson;
  }

  Future<dynamic> postMultipartAPICall(Uri url, Map<String, String> fields,
      List<Map<String, dynamic>> files) async {
    var responseJson;

    try {
      var request = MultipartRequest('POST', url);

      // Add fields to the request
      request.fields.addAll(fields);
      if (files.isNotEmpty) {
        for (var i = 0; i < files.length; i++) {
          request.files.add(await MultipartFile.fromPath(
              files[i]['key'], files[i]['filePath']));
        }
      }
      request.headers.addAll(headers);
      // Send the request
      var response = await request.send().timeout(Duration(seconds: 50));
      // Read the response
      var responseString = await response.stream.bytesToString();

      responseJson = _response(Response(responseString, response.statusCode));
    } on SocketException catch (e) {
      throw ApiException('No Internet connection');
    } on TimeoutException {
      throw ApiException('Something went wrong, Server not Responding');
    } on Exception {
      throw ApiException('Something went wrong');
    }

    return responseJson;
  }

  Future<dynamic> getAPICall(
    Uri url,
  ) async {
    var responseJson;
    try {
      final response = await get(url, headers: {
        'Accept': 'application/json',
      }).timeout(Duration(seconds: timeOut));
      responseJson = _response(response);
    } on SocketException {
      return {"status": false, "message": "No Internet Connection"};
    } on TimeoutException {
      return {
        "status": false,
        "message": "Something went wrong, try again later"
      };
    } on Exception {
      return {"status": false, "message": "Something went wrong"};
    }
    return responseJson;
  }

  dynamic _response(Response response) {
    switch (response.statusCode) {
      case 200:
        return TestOtp.read(json.decode(response.body.toString()));
      case 400:
        var responseJson = json.decode(response.body.toString());
        return responseJson;
      case 401:
      case 403:
        var responseJson = json.decode(response.body.toString());
        return responseJson;
      case 500:
      default:
        var responseJson = json.decode(response.body.toString());
        return responseJson;
    }
  }
}

class CustomException implements Exception {
  final _message;
  final _prefix;
  CustomException([this._message, this._prefix]);
  String toString() {
    return "$_prefix$_message";
  }
}

class FetchDataException extends CustomException {
  FetchDataException([message])
      : super(message, "Error During Communication: ");
}

class BadRequestException extends CustomException {
  BadRequestException([message]) : super(message, "Invalid Request: ");
}

class UnauthorisedException extends CustomException {
  UnauthorisedException([message]) : super(message, "Unauthorised: ");
}

class InvalidInputException extends CustomException {
  InvalidInputException([message]) : super(message, "Invalid Input: ");
}

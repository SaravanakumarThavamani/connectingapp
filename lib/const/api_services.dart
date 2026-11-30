import 'package:connectingapp/const/api_status.dart';
import 'package:http/http.dart' as http;

class Apiservices {
  Map<String, String> getHeader() {
    return {
      //   "Authorization": "Bearer ${tokenDataService.accessToken}",
      'Content-Type': 'application/json',
      "Accept": 'application/json',
    };
  }

  Future<dynamic> getServies(String url) async {
    final uri = Uri.parse(url);
    final response = await http.get(uri, headers: getHeader());
    if (response.statusCode == 200 || response.statusCode == 201) {
      return SuccessStatus(responsemessage: response.body, statuscode: 200);
    }
    return FailureStatus(
      responsemessage: response.body,
      statuscode: response.statusCode,
    );
  }
}

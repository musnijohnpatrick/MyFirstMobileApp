import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_typeahead/flutter_typeahead.dart';
import 'package:geolocator/geolocator.dart';

class WeatherPage extends StatefulWidget {
  const WeatherPage({super.key});

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  String _city = 'Manila';
  String _temperature = '';
  String _description = '';
  String _iconUrl = '';
  String _fullLocation = '';
  bool _isLoading = false;
  String _errorMessage = '';

  final String _apiKey = 'd273edc23f8a0e7fd815c46991dea6e6';
  final TextEditingController _cityController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchWeather();
  }

  Future<void> _fetchWeather() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final url = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather?q=$_city&appid=$_apiKey&units=metric',
      );
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _temperature = '${data['main']['temp']} °C';
          _description = data['weather'][0]['description'];
          _iconUrl =
              'http://openweathermap.org/img/wn/${data['weather'][0]['icon']}@2x.png';
        });
      } else {
        setState(() {
          _errorMessage = 'City not found!';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fetching weather data!';
      });
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _fetchWeatherByLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() {
        _errorMessage = 'Location services are disabled.';
      });
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        setState(() {
          _errorMessage = 'Location permission denied.';
        });
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      setState(() {
        _errorMessage = 'Location permissions permanently denied.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      final reverseGeoUrl = Uri.parse(
        'http://api.openweathermap.org/geo/1.0/reverse?lat=${position.latitude}&lon=${position.longitude}&limit=1&appid=$_apiKey',
      );
      final reverseResponse = await http.get(reverseGeoUrl);

      String cityName = 'Unknown';
      String fullLocation = '';

      if (reverseResponse.statusCode == 200) {
        final geoData = jsonDecode(reverseResponse.body);
        if (geoData.isNotEmpty) {
          cityName = geoData[0]['name'] ?? 'Unknown';
          final state = geoData[0]['state'] ?? '';
          final country = geoData[0]['country'] ?? '';
          fullLocation =
              '$cityName${state.isNotEmpty ? ', $state' : ''}, $country';
        }
      }

      final weatherUrl = Uri.parse(
        'https://api.openweathermap.org/data/2.5/weather?lat=${position.latitude}&lon=${position.longitude}&appid=$_apiKey&units=metric',
      );
      final weatherResponse = await http.get(weatherUrl);

      if (weatherResponse.statusCode == 200) {
        final data = jsonDecode(weatherResponse.body);
        setState(() {
          _city = cityName;
          _fullLocation = fullLocation;
          _temperature = '${data['main']['temp']} °C';
          _description = data['weather'][0]['description'];
          _iconUrl =
              'http://openweathermap.org/img/wn/${data['weather'][0]['icon']}@2x.png';
        });
      } else {
        setState(() {
          _errorMessage = 'Unable to get weather for your location.';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error fetching location weather: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<List<String>> _getSuggestions(String query) async {
    if (query.isEmpty) return [];

    final url = Uri.parse(
      'http://api.openweathermap.org/geo/1.0/direct?q=$query&limit=8&appid=$_apiKey',
    );
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data
          .map(
            (item) =>
                '${item['name']}${item['state'] != null ? ', ${item['state']}' : ''}, ${item['country']}',
          )
          .toList();
    } else {
      return [];
    }
  }

  void _onSuggestionSelected(String suggestion) {
    List<String> parts = suggestion.split(',').map((e) => e.trim()).toList();

    setState(() {
      _city = parts.isNotEmpty ? parts[0] : 'Unknown';
      _fullLocation = suggestion;
    });

    _fetchWeather();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true, // ✅ Allow scrolling when keyboard appears
      appBar: AppBar(
        title: const Text(
          'Weather',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 24,
            color: Colors.white,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF032B4E),
        actions: [
          IconButton(
            icon: const Icon(Icons.my_location, color: Colors.white),
            tooltip: 'Use Current Location',
            onPressed: _fetchWeatherByLocation,
          ),
        ],
      ),
      body: Stack(
        children: [
          SizedBox.expand(
            child: Image.asset('images/Homepage-bg.png', fit: BoxFit.cover),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TypeAheadField<String>(
                    suggestionsCallback: (pattern) async {
                      return await _getSuggestions(pattern);
                    },
                    itemBuilder: (context, suggestion) {
                      return ListTile(
                        leading: const Icon(Icons.location_on),
                        title: Text(suggestion),
                      );
                    },
                    onSelected: (suggestion) {
                      _onSuggestionSelected(suggestion);
                    },
                    builder: (context, controller, focusNode) {
                      return TextField(
                        controller: controller,
                        focusNode: focusNode,
                        decoration: InputDecoration(
                          hintText: 'Search city or municipality...',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                          filled: true,
                          fillColor: Colors.white70,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  _isLoading
                      ? const CircularProgressIndicator()
                      : _errorMessage.isNotEmpty
                      ? Text(
                          _errorMessage,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 18,
                          ),
                        )
                      : Column(
                          children: [
                            const SizedBox(height: 20),
                            Icon(
                              Icons.location_on,
                              color: Colors.white70,
                              size: 24,
                            ),
                            Text(
                              _fullLocation.isNotEmpty ? _fullLocation : _city,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_iconUrl.isNotEmpty)
                              Image.network(_iconUrl, width: 100, height: 100),
                            const SizedBox(height: 20),
                            Text(
                              _temperature,
                              style: const TextStyle(
                                fontSize: 60,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF032B4E),
                              ),
                            ),
                            const SizedBox(height: 200),
                            Text(
                              _description.isNotEmpty
                                  ? '${_description[0].toUpperCase()}${_description.substring(1)}'
                                  : '',
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF032B4E),
                              ),
                            ),
                          ],
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

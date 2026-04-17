import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'package:http/http.dart' as http;

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final MapController mapController = MapController();
  final TextEditingController textController = TextEditingController();
  LatLng? currentLoction;
  LatLng? destinationLoction;
  final Location location = Location();
  bool isLoading = true;
  List<LatLng> route = [];
  Future initialize() async {
    if (await checkLocationPermission()) return;
    location.onLocationChanged.listen((LocationData currentLoc) {
      setState(() {
        currentLoction = LatLng(currentLoc.latitude!, currentLoc.longitude!);
        isLoading = false;
      });
    });
  }

  Future<bool> checkLocationPermission() async {
    bool serviceEnabled;
    PermissionStatus permissionStatus;
    serviceEnabled = await location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await location.requestService();
      if (!serviceEnabled) {
        return true;
      }
    }
    try {
      if (kIsWeb) return false;
      permissionStatus = await location.hasPermission();
      if (permissionStatus == PermissionStatus.denied) {
        return true;
      }
    } catch (e) {
      debugPrint(e.toString());
    }
    return false;
  }

  Future fetchCoordintesPoints(String location) async {
    final url = Uri.parse(
      "https://nominatim.openstreetmap.org/search?q=$location&format=json&limit=1",
    );
    final response = await http.get(url);
    final data = jsonDecode(response.body);
    if (data.isNotEmpty) {
      final lat = double.parse(data[0]['lat']);
      final lng = double.parse(data[0]['lon']);
      setState(() {
        destinationLoction = LatLng(lat, lng);
      });
      await fetchRoute();
    } else {
      print("error");
    }
  }

  Future fetchRoute() async {
    if (currentLoction == null || destinationLoction == null) return;
    final url = Uri.parse(
      "https://router.project-osrm.org/route/v1/driving/${currentLoction!.longitude},${currentLoction!.latitude};${destinationLoction!.longitude},${destinationLoction!.latitude}?overview=full&geometries=polyline",
    );
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final gemoetry = data['routes'][0]['geometry'];
      decodePolyline(gemoetry);
    } else {
      print("error");
    }
  }

  void decodePolyline(String gemoetry) {
    final List<PointLatLng> polylinePoints = PolylinePoints.decodePolyline(
      gemoetry,
    );
    setState(() {
      route = polylinePoints.map<LatLng>((e) {
        return LatLng(e.latitude, e.longitude);
      }).toList();
    });
  }

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    initialize();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Maps")),

      body: Stack(
        children: [
          isLoading
              ? Center(child: CircularProgressIndicator())
              : FlutterMap(
                  options: MapOptions(
                    initialCenter: currentLoction ?? LatLng(30.0444, 30.2357),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                      subdomains: ['a', 'b', 'c'],
                      maxZoom: 19,
                    ),
                    if (destinationLoction != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: destinationLoction!,
                            child: Icon(
                              Icons.location_on,
                              color: Colors.red,
                              size: 40,
                            ),
                          ),
                        ],
                      ),

                    if (currentLoction != null && destinationLoction != null)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: route,
                            color: Colors.blue,
                            strokeWidth: 5,
                          ),
                        ],
                      ),
                  ],
                ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                controller: textController,
                decoration: InputDecoration(
                  hintText: "Enter destination",
                  border: OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(Icons.search),
                    onPressed: () {
                      fetchCoordintesPoints(textController.text);
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

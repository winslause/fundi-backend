import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'api_service.dart';
import 'location_service.dart';

/// Widget to display nearby users on a map
class NearbyUsersMap extends StatefulWidget {
  final bool isClient; // true if client looking for fundis, false if fundi looking for clients
  final double radius;
  
  const NearbyUsersMap({
    super.key,
    required this.isClient,
    this.radius = 10,
  });
  
  @override
  State<NearbyUsersMap> createState() => _NearbyUsersMapState();
}

class _NearbyUsersMapState extends State<NearbyUsersMap> {
  List<dynamic> _nearbyUsers = [];
  LatLng? _myLocation;
  bool _isLoading = true;
  String? _error;
  final MapController _mapController = MapController();
  
  @override
  void initState() {
    super.initState();
    _loadNearbyUsers();
  }
  
  Future<void> _loadNearbyUsers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final response = await ApiService.getNearbyUsers(radius: widget.radius);
      
      if (response.success && response.data != null) {
        setState(() {
          _nearbyUsers = response.data['nearby_users'] ?? [];
          if (response.data['your_location'] != null) {
            _myLocation = LatLng(
              response.data['your_location']['latitude'],
              response.data['your_location']['longitude'],
            );
          }
          _isLoading = false;
        });
        
        // Center map on user location
        if (_myLocation != null) {
          _mapController.move(_myLocation!, 14);
        }
      } else {
        setState(() {
          _error = response.message;
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to load nearby users';
        _isLoading = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFFB87333),
          child: Row(
            children: [
              Icon(
                widget.isClient ? Icons.search : Icons.people,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Text(
                widget.isClient ? 'Nearby Fundis' : 'Nearby Clients',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: _loadNearbyUsers,
              ),
            ],
          ),
        ),
        
        // Map
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.error_outline, size: 48, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          Text(_error!, style: TextStyle(color: Colors.grey[600])),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loadNearbyUsers,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  : FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _myLocation ?? const LatLng(-1.2921, 36.8219), // Nairobi default
                        initialZoom: 13,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.fundi',
                        ),
                        
                        // My location marker
                        if (_myLocation != null)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _myLocation!,
                                width: 40,
                                height: 40,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 3),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.blue.withOpacity(0.3),
                                        blurRadius: 10,
                                        spreadRadius: 5,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        
                        // Nearby users markers
                        MarkerLayer(
                          markers: _nearbyUsers.map((user) {
                            return Marker(
                              point: LatLng(
                                user['latitude'] ?? 0,
                                user['longitude'] ?? 0,
                              ),
                              width: 50,
                              height: 60,
                              child: GestureDetector(
                                onTap: () => _showUserDetails(user),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: widget.isClient 
                                            ? const Color(0xFFB87333) 
                                            : Colors.green,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.white, width: 2),
                                      ),
                                      child: Icon(
                                        widget.isClient ? Icons.build : Icons.person,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                    Container(
                                      width: 2,
                                      height: 8,
                                      color: Colors.grey[400],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
        ),
        
        // Nearby users list
        if (_nearbyUsers.isNotEmpty)
          Container(
            height: 120,
            color: Colors.grey[100],
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              itemCount: _nearbyUsers.length,
              itemBuilder: (context, index) {
                final user = _nearbyUsers[index];
                return _buildUserCard(user);
              },
            ),
          ),
      ],
    );
  }
  
  Widget _buildUserCard(dynamic user) {
    return Container(
      width: 140,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFB87333),
                child: Text(
                  user['name']?.toString().substring(0, 1).toUpperCase() ?? '?',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  user['name'] ?? 'Unknown',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (user['title'] != null)
            Text(
              user['title'],
              style: TextStyle(fontSize: 10, color: Colors.grey[600]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          const Spacer(),
          Row(
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 14),
              const SizedBox(width: 2),
              Text(
                '${user['rating'] ?? 0}',
                style: const TextStyle(fontSize: 11),
              ),
              const Spacer(),
              if (user['distance'] != null)
                Text(
                  '${user['distance']} km',
                  style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                ),
            ],
          ),
        ],
      ),
    );
  }
  
  void _showUserDetails(dynamic user) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: const Color(0xFFB87333),
                  child: Text(
                    user['name']?.toString().substring(0, 1).toUpperCase() ?? '?',
                    style: const TextStyle(color: Colors.white, fontSize: 24),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['name'] ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (user['title'] != null)
                        Text(
                          user['title'],
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                    ],
                  ),
                ),
                if (user['is_verified'] == true)
                  const Icon(Icons.verified, color: Colors.blue),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.star, color: Colors.amber),
                Text(' ${user['rating'] ?? 0}'),
                Text(' (${user['review_count'] ?? 0} reviews)'),
                const Spacer(),
                if (user['distance'] != null)
                  Text('${user['distance']} km away'),
              ],
            ),
            if (user['bio'] != null) ...[
              const SizedBox(height: 16),
              Text(user['bio'], maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
            if (user['hourly_rate'] != null) ...[
              const SizedBox(height: 16),
              Text(
                'KSh ${user['hourly_rate']}/hour',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB87333),
                ),
              ),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  // TODO: Navigate to chat or profile
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFB87333),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text('Contact', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

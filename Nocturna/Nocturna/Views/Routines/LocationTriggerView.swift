import SwiftUI
import MapKit

struct LocationTriggerView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var locationService = LocationService.shared

    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194),
        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
    )

    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var radius: Double = 100 // meters
    @State private var searchText = ""
    @State private var showingSearch = false
    @State private var addressString = ""
    @State private var isLoading = false

    let routine: Routine
    let onSave: (TriggerData) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Map View
                ZStack(alignment: .top) {
                    Map(coordinateRegion: $region, interactionModes: .all, annotationItems: selectedCoordinate != nil ? [MapMarker(coordinate: selectedCoordinate!)] : []) { marker in
                        MapAnnotation(coordinate: marker.coordinate) {
                            Circle()
                                .fill(AppColors.primaryPurple.opacity(0.3))
                                .frame(width: radiusInPoints, height: radiusInPoints)
                                .overlay(
                                    Circle()
                                        .stroke(AppColors.primaryPurple, lineWidth: 2)
                                )
                                .overlay(
                                    Image(systemName: "mappin.circle.fill")
                                        .font(.title)
                                        .foregroundColor(AppColors.primaryPurple)
                                )
                        }
                    }
                    .frame(height: 400)
                    .onTapGesture(coordinateSpace: .local) { location in
                        handleMapTap(at: location)
                    }

                    // Search Bar Overlay
                    VStack {
                        HStack {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(AppColors.secondaryText)

                            TextField("Search location...", text: $searchText)
                                .textFieldStyle(.plain)
                                .foregroundColor(AppColors.primaryText)
                                .onSubmit {
                                    searchLocation()
                                }

                            if !searchText.isEmpty {
                                Button {
                                    searchText = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(AppColors.secondaryText)
                                }
                            }
                        }
                        .padding()
                        .background(AppColors.cardBackground)
                        .cornerRadius(12)
                        .shadow(radius: 4)
                        .padding()

                        Spacer()
                    }
                }

                // Controls
                VStack(spacing: 20) {
                    // Current Location Button
                    Button {
                        centerOnCurrentLocation()
                    } label: {
                        HStack {
                            Image(systemName: "location.fill")
                            Text("Use Current Location")
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(AppColors.accentBlue)

                    // Address Display
                    if !addressString.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Selected Location")
                                .font(.caption)
                                .foregroundColor(AppColors.secondaryText)

                            Text(addressString)
                                .font(.subheadline)
                                .foregroundColor(AppColors.primaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .cardStyle()
                    }

                    // Radius Slider
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Trigger Radius")
                                .font(.headline)
                                .foregroundColor(AppColors.primaryText)

                            Spacer()

                            Text(formatRadius(radius))
                                .font(.headline)
                                .foregroundColor(AppColors.primaryPurple)
                        }

                        Slider(value: $radius, in: 50...400, step: 10)
                            .accentColor(AppColors.primaryPurple)

                        Text("Routine will trigger when you enter this area")
                            .font(.caption)
                            .foregroundColor(AppColors.secondaryText)
                    }
                    .padding()
                    .cardStyle()

                    // Save Button
                    Button {
                        saveLocationTrigger()
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Save Location Trigger")
                                .fontWeight(.semibold)
                        }
                    }
                    .primaryButtonStyle()
                    .disabled(selectedCoordinate == nil)

                    Spacer()
                }
                .padding()
            }
            .background(AppColors.darkBackground)
            .navigationTitle("Set Location Trigger")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .alert("Location Permission Required", isPresented: .constant(locationService.isDenied)) {
                Button("Open Settings") {
                    locationService.openSettings()
                }
                Button("Cancel", role: .cancel) {
                    dismiss()
                }
            } message: {
                Text("Please enable location services for Nocturna in Settings to use location-based triggers.")
            }
            .overlay {
                if isLoading {
                    ProgressView()
                        .scaleEffect(1.5)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black.opacity(0.3))
                }
            }
            .onAppear {
                loadExistingTrigger()
                requestLocationPermission()
            }
        }
    }

    // MARK: - Computed Properties

    private var radiusInPoints: CGFloat {
        // Approximate conversion from meters to map points
        // This is a rough estimate and varies by latitude
        let metersPerPoint = region.span.latitudeDelta * 111_000 / 400
        return CGFloat(radius / metersPerPoint)
    }

    // MARK: - Helper Methods

    private func handleMapTap(at location: CGPoint) {
        // Convert tap location to coordinates
        // This is simplified - in real implementation you'd use MapKit's conversion
        let latitude = region.center.latitude + (Double(location.y - 200) / 200.0) * region.span.latitudeDelta
        let longitude = region.center.longitude + (Double(location.x - 200) / 200.0) * region.span.longitudeDelta

        selectedCoordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)

        // Reverse geocode to get address
        Task {
            do {
                isLoading = true
                addressString = try await locationService.reverseGeocodeLocation(selectedCoordinate!)
                isLoading = false
            } catch {
                print("Failed to reverse geocode: \(error)")
                isLoading = false
            }
        }
    }

    private func centerOnCurrentLocation() {
        guard let currentLocation = locationService.currentLocation else {
            // Request location update
            locationService.startUpdatingLocation()
            return
        }

        withAnimation {
            region.center = currentLocation.coordinate
            selectedCoordinate = currentLocation.coordinate
        }

        // Reverse geocode
        Task {
            do {
                isLoading = true
                addressString = try await locationService.reverseGeocodeLocation(currentLocation.coordinate)
                isLoading = false
            } catch {
                print("Failed to reverse geocode: \(error)")
                isLoading = false
            }
        }
    }

    private func searchLocation() {
        guard !searchText.isEmpty else { return }

        Task {
            do {
                isLoading = true
                let coordinate = try await locationService.geocodeAddress(searchText)

                withAnimation {
                    region.center = coordinate
                    selectedCoordinate = coordinate
                    addressString = searchText
                }

                isLoading = false
            } catch {
                print("Failed to geocode address: \(error)")
                isLoading = false
            }
        }
    }

    private func saveLocationTrigger() {
        guard let coordinate = selectedCoordinate else { return }

        let triggerData = TriggerData(
            hour: nil,
            minute: nil,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            radius: radius,
            daysOfWeek: nil
        )

        onSave(triggerData)

        // Add geofence
        do {
            try locationService.addGeofence(for: routine)
        } catch {
            print("Failed to add geofence: \(error)")
        }

        dismiss()
    }

    private func loadExistingTrigger() {
        if let triggerData = routine.triggerData,
           let latitude = triggerData.latitude,
           let longitude = triggerData.longitude,
           let existingRadius = triggerData.radius {

            let coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            selectedCoordinate = coordinate
            radius = existingRadius

            withAnimation {
                region.center = coordinate
            }

            // Reverse geocode to get address
            Task {
                do {
                    addressString = try await locationService.reverseGeocodeLocation(coordinate)
                } catch {
                    print("Failed to reverse geocode: \(error)")
                }
            }
        }
    }

    private func requestLocationPermission() {
        if locationService.needsAuthorization {
            locationService.requestAuthorization()
        }
    }

    private func formatRadius(_ meters: Double) -> String {
        if meters < 1000 {
            return String(format: "%.0f m", meters)
        } else {
            return String(format: "%.1f km", meters / 1000.0)
        }
    }
}

// MARK: - Map Marker

struct MapMarker: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}

// MARK: - Preview

#Preview {
    let context = PersistenceController.preview.container.viewContext
    let routine = Routine(context: context, name: "Test", iconName: "map", colorHex: "#8B7FD9", triggerType: "location")

    return LocationTriggerView(routine: routine) { _ in }
        .preferredColorScheme(.dark)
}

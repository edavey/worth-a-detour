import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

// Connects to data-controller="map"
export default class extends Controller {
  static values = {
    coordinates: Array,
    bounds: Array,
    markers: Array,
    center: Array,
    zoom: { type: Number, default: 13 }
  }

  connect() {
    this.initializeMap()
    this.drawRoute()
    this.addMarkers()
    this.setViewOrFitBounds()
  }

  initializeMap() {
    this.map = L.map(this.element)

    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors',
      maxZoom: 19
    }).addTo(this.map)
  }

  drawRoute() {
    if (!this.hasCoordinatesValue || this.coordinatesValue.length === 0) {
      return
    }

    const polyline = L.polyline(this.coordinatesValue, {
      color: "#0066cc",
      weight: 4,
      opacity: 0.8
    }).addTo(this.map)
  }

  addMarkers() {
    if (!this.hasMarkersValue || this.markersValue.length === 0) {
      return
    }

    this.markersValue.forEach(marker => {
      const m = L.marker([marker.lat, marker.lng]).addTo(this.map)
      const popupContent = this.buildPopupContent(marker)
      if (popupContent) {
        m.bindPopup(popupContent, { maxWidth: 250 })
      }
    })
  }

  buildPopupContent(marker) {
    const parts = []

    if (marker.thumbnail_url) {
      const largeUrl = marker.large_url || marker.thumbnail_url
      parts.push(
        `<a href="${largeUrl}" target="_blank" class="photo-popup-link">` +
        `<img src="${marker.thumbnail_url}" alt="${marker.title || 'Photo'}" ` +
        `class="photo-popup-thumbnail" loading="lazy" />` +
        `</a>`
      )
    }

    if (marker.title) {
      parts.push(`<p class="photo-popup-title">${marker.title}</p>`)
    }

    return parts.length > 0 ? parts.join('') : null
  }

  setViewOrFitBounds() {
    // If we have explicit center, use that
    if (this.hasCenterValue && this.centerValue.length === 2) {
      this.map.setView(this.centerValue, this.zoomValue)
      return
    }

    // If we have bounds, fit to them
    if (this.hasBoundsValue && this.boundsValue.length === 2) {
      this.map.fitBounds(this.boundsValue, {
        padding: [20, 20]
      })
      return
    }

    // If we have markers, fit to their bounds
    if (this.hasMarkersValue && this.markersValue.length > 0) {
      const markerBounds = this.markersValue.map(m => [m.lat, m.lng])
      this.map.fitBounds(markerBounds, {
        padding: [20, 20],
        maxZoom: 15
      })
      return
    }

    // Default view
    this.map.setView([51.505, -0.09], this.zoomValue)
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}

import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

// Connects to data-controller="map"
export default class extends Controller {
  static values = {
    coordinates: Array,
    bounds: Array
  }

  connect() {
    this.initializeMap()
    this.drawRoute()
    this.fitToBounds()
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

  fitToBounds() {
    if (!this.hasBoundsValue || this.boundsValue.length !== 2) {
      // Default to a reasonable view if no bounds
      this.map.setView([51.505, -0.09], 13)
      return
    }

    this.map.fitBounds(this.boundsValue, {
      padding: [20, 20]
    })
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}

import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

// Connects to data-controller="map"
export default class extends Controller {
  static values = {
    coordinates: Array,
    bounds: Array,
    markers: Array,
    center: Array,
    zoom: { type: Number, default: 13 },
    poisUrl: String
  }

  static targets = ["mapElement", "poiButton", "zoomMessage", "poiPanel", "poiList"]

  // Minimum zoom level for POI fetching
  static MIN_POI_ZOOM = 10

  connect() {
    this.initializeMap()
    this.drawRoute()
    this.addMarkers()
    this.setViewOrFitBounds()
    this.setupZoomTracking()
    this.poiMarkers = []
  }

  initializeMap() {
    const mapElement = this.hasMapElementTarget ? this.mapElementTarget : this.element
    this.map = L.map(mapElement)

    // Store reference for testing
    mapElement._leaflet_map = this.map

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

  setupZoomTracking() {
    this.updatePoiButtonState()
    this.map.on("zoomend", () => this.updatePoiButtonState())
  }

  updatePoiButtonState() {
    if (!this.hasPoiButtonTarget) return

    const currentZoom = this.map.getZoom()
    const canFetchPois = currentZoom >= this.constructor.MIN_POI_ZOOM

    this.poiButtonTarget.disabled = !canFetchPois

    if (this.hasZoomMessageTarget) {
      this.zoomMessageTarget.style.display = canFetchPois ? "none" : "block"
    }
  }

  async fetchPois() {
    if (!this.hasPoisUrlValue) return

    const bounds = this.map.getBounds()
    const params = new URLSearchParams({
      south: bounds.getSouth(),
      west: bounds.getWest(),
      north: bounds.getNorth(),
      east: bounds.getEast()
    })

    this.poiButtonTarget.disabled = true
    this.poiButtonTarget.textContent = "Loading..."

    try {
      const response = await fetch(`${this.poisUrlValue}?${params}`)
      const data = await response.json()

      if (response.ok) {
        this.displayPois(data.pois)
      } else {
        this.showPoiError(data.error || "Failed to fetch POIs")
      }
    } catch (error) {
      this.showPoiError("Network error fetching POIs")
    } finally {
      this.poiButtonTarget.textContent = "Suggest Points of Interest"
      this.updatePoiButtonState()
    }
  }

  displayPois(pois) {
    // Clear existing POI markers
    this.clearPoiMarkers()

    if (pois.length === 0) {
      this.showNoPoisMessage()
      return
    }

    // Add POI markers with different colour (orange)
    const poiIcon = L.divIcon({
      className: "poi-marker",
      html: '<div class="poi-marker-inner"></div>',
      iconSize: [24, 24],
      iconAnchor: [12, 12]
    })

    pois.forEach(poi => {
      const marker = L.marker([poi.lat, poi.lon], { icon: poiIcon }).addTo(this.map)
      marker.bindPopup(this.buildPoiPopup(poi), { maxWidth: 250 })
      this.poiMarkers.push(marker)
    })

    // Update the POI list in the aside
    this.updatePoiList(pois)

    // Show the POI panel
    if (this.hasPoiPanelTarget) {
      this.poiPanelTarget.classList.add("is-visible")
    }
  }

  buildPoiPopup(poi) {
    return `
      <div class="poi-popup">
        <h3 class="poi-popup-name">${poi.name}</h3>
        <p class="poi-popup-category">${poi.category}</p>
        <a href="${poi.osm_url}" target="_blank" rel="noopener noreferrer" class="poi-popup-link">
          View on OpenStreetMap
        </a>
      </div>
    `
  }

  updatePoiList(pois) {
    if (!this.hasPoiListTarget) return

    this.poiListTarget.innerHTML = pois.map(poi => `
      <li class="poi-list-item" data-poi-id="${poi.id}">
        <strong class="poi-name">${poi.name}</strong>
        <span class="poi-category">${poi.category}</span>
      </li>
    `).join("")
  }

  clearPoiMarkers() {
    this.poiMarkers.forEach(marker => marker.remove())
    this.poiMarkers = []
  }

  showNoPoisMessage() {
    if (this.hasPoiListTarget) {
      this.poiListTarget.innerHTML = '<li class="poi-list-empty">No points of interest found in this area.</li>'
    }
    if (this.hasPoiPanelTarget) {
      this.poiPanelTarget.classList.add("is-visible")
    }
  }

  showPoiError(message) {
    if (this.hasPoiListTarget) {
      this.poiListTarget.innerHTML = `<li class="poi-list-error">${message}</li>`
    }
    if (this.hasPoiPanelTarget) {
      this.poiPanelTarget.classList.add("is-visible")
    }
  }

  disconnect() {
    if (this.map) {
      this.map.remove()
    }
  }
}

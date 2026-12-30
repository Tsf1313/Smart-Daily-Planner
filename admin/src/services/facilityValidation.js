export function validateFacilityFields({ name, latitude, longitude }) {
  const errors = {}
  const trimmedName = typeof name === 'string' ? name.trim() : ''
  const latitudeText = typeof latitude === 'number' ? String(latitude) : latitude
  const longitudeText = typeof longitude === 'number' ? String(longitude) : longitude

  if (!trimmedName) {
    errors.name = 'Facility name is required.'
  } else if (trimmedName.length > 150) {
    errors.name = 'Facility name must be 150 characters or fewer.'
  }

  const latitudeValue = Number(latitudeText)
  if (typeof latitudeText !== 'string' || !latitudeText.trim()) {
    errors.latitude = 'Latitude is required.'
  } else if (!Number.isFinite(latitudeValue)) {
    errors.latitude = 'Enter a finite latitude between -90 and 90.'
  } else if (latitudeValue < -90 || latitudeValue > 90) {
    errors.latitude = 'Latitude must be between -90 and 90.'
  }

  const longitudeValue = Number(longitudeText)
  if (typeof longitudeText !== 'string' || !longitudeText.trim()) {
    errors.longitude = 'Longitude is required.'
  } else if (!Number.isFinite(longitudeValue)) {
    errors.longitude = 'Enter a finite longitude between -180 and 180.'
  } else if (longitudeValue < -180 || longitudeValue > 180) {
    errors.longitude = 'Longitude must be between -180 and 180.'
  }

  return {
    errors,
    values:
      Object.keys(errors).length > 0
        ? null
        : {
            name: trimmedName,
            latitude: latitudeValue,
            longitude: longitudeValue,
          },
  }
}

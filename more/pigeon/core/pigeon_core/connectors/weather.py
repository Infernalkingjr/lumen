"""Weather from Open-Meteo, which needs no account. It gets a place name and nothing else."""
from ..account import PigeonError
from .base import Connector, action
from .net import api

# https://open-meteo.com/en/docs lists these numbers.
SKY = {0: "clear", 1: "mostly clear", 2: "partly cloudy", 3: "cloudy", 45: "fog", 48: "icy fog", 51: "light drizzle", 53: "drizzle", 55: "heavy drizzle",
       56: "freezing drizzle", 57: "freezing drizzle", 61: "light rain", 63: "rain", 65: "heavy rain", 66: "freezing rain", 67: "freezing rain", 71: "light snow",
       73: "snow", 75: "heavy snow", 77: "snow grains", 80: "light showers", 81: "showers", 82: "heavy showers", 85: "snow showers", 86: "heavy snow showers",
       95: "thunderstorm", 96: "thunderstorm with hail", 99: "thunderstorm with hail"}


class Weather(Connector):
    id, name, icon = "weather", "Weather", "partly_cloudy_day"
    about = "The forecast for any place."

    @action("Now and the next days", place="a town or city", days="1 to 14")
    def forecast(self, place: str, days: int = 5):
        spots = api("https://geocoding-api.open-meteo.com/v1/search", self.name, {"name": place, "count": 1}).get("results")
        if not spots:
            raise PigeonError(f"There's no place called {place}.")
        spot = spots[0]
        found = api("https://api.open-meteo.com/v1/forecast", self.name, {
            "latitude": spot["latitude"], "longitude": spot["longitude"], "timezone": "auto", "forecast_days": max(1, min(days, 14)),
            "current": "temperature_2m,apparent_temperature,weather_code,wind_speed_10m",
            "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"})
        now, daily = found["current"], found["daily"]
        return {"place": ", ".join(x for x in (spot["name"], spot.get("country")) if x), "units": "Celsius, km/h",
                "now": {"sky": SKY.get(now["weather_code"], ""), "temperature": now["temperature_2m"], "feels_like": now["apparent_temperature"], "wind": now["wind_speed_10m"]},
                "days": [{"day": d, "sky": SKY.get(c, ""), "high": hi, "low": lo, "rain_chance": r} for d, c, hi, lo, r in zip(
                    daily["time"], daily["weather_code"], daily["temperature_2m_max"], daily["temperature_2m_min"], daily["precipitation_probability_max"])]}

"""Sample data served by the API: one energy reading per meter.

The data is fixed on purpose. The API holds no state, so any number of copies
of the container can answer the same request.
"""

SAMPLE_READINGS = [
    {"meterId": "MTR-1001", "kwh": 12.4},
    {"meterId": "MTR-1002", "kwh": 8.9},
    {"meterId": "MTR-1003", "kwh": 15.7},
    {"meterId": "MTR-1004", "kwh": 6.2},
    {"meterId": "MTR-1005", "kwh": 10.8},
]

# Retry backoff sleeps are pinned to zero so retry tests stay fast and
# deterministic; the retry *logic* is exercised regardless of the delay.
Application.put_env(:nombaone, :base_backoff_ms, 0)
Application.put_env(:nombaone, :max_backoff_ms, 0)

# The live integration suite is opt-in; exclude it unless explicitly requested.
ExUnit.configure(exclude: [:integration])
ExUnit.start()

defmodule Nombaone.WebhookEndpoints do
  @moduledoc """
  Webhook endpoints — register and manage the URLs that receive signed events.

  To *verify* incoming deliveries in your handler, use `Nombaone.Webhooks` (the
  crypto helper), not this REST resource. Deliveries under an endpoint live in
  `Nombaone.WebhookEndpoints.Deliveries`.
  """

  use Nombaone.Resource

  alias Nombaone.{RotatedWebhookSecret, WebhookEndpoint, WebhookEndpointWithSecret}

  @doc """
  Register an endpoint. The response includes the full `signing_secret`
  **exactly once** — store it in your secret manager immediately.

  ## Example

      {:ok, endpoint} =
        Nombaone.WebhookEndpoints.create(client, %{
          url: "https://example.com/nombaone/webhooks",
          enabled_events: ["invoice.paid", "invoice.payment_failed"]
        })

      store_secret(endpoint.signing_secret)
  """
  @spec create(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, WebhookEndpointWithSecret.t()} | {:error, Nombaone.Error.t()}
  def create(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/webhooks", body: params, options: opts},
      WebhookEndpointWithSecret
    )
  end

  @doc "Raising variant of `create/3`."
  @spec create!(Nombaone.Client.t(), map(), keyword()) :: WebhookEndpointWithSecret.t()
  def create!(client, params, opts \\ []), do: unwrap!(create(client, params, opts))

  @doc "Retrieve an endpoint by id."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, WebhookEndpoint.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/webhooks/#{encode_segment(id)}", options: opts},
      WebhookEndpoint
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: WebhookEndpoint.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc "Update url, event subscription (`:enabled_events`), or `:disabled` state."
  @spec update(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, WebhookEndpoint.t()} | {:error, Nombaone.Error.t()}
  def update(client, id, params, opts \\ []) do
    API.request(
      client,
      %{method: :patch, path: "/webhooks/#{encode_segment(id)}", body: params, options: opts},
      WebhookEndpoint
    )
  end

  @doc "Raising variant of `update/4`."
  @spec update!(Nombaone.Client.t(), String.t(), map(), keyword()) :: WebhookEndpoint.t()
  def update!(client, id, params, opts \\ []), do: unwrap!(update(client, id, params, opts))

  @doc "List your endpoints, newest first."
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(
      client,
      %{method: :get, path: "/webhooks", query: params, options: opts},
      WebhookEndpoint
    )
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc "Delete an endpoint. Pending deliveries to it are retired."
  @spec delete(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, WebhookEndpoint.t()} | {:error, Nombaone.Error.t()}
  def delete(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :delete, path: "/webhooks/#{encode_segment(id)}", options: opts},
      WebhookEndpoint
    )
  end

  @doc "Raising variant of `delete/3`."
  @spec delete!(Nombaone.Client.t(), String.t(), keyword()) :: WebhookEndpoint.t()
  def delete!(client, id, opts \\ []), do: unwrap!(delete(client, id, opts))

  @doc """
  Rotate the signing secret. The new secret is returned **exactly once**; the
  old one is briefly honored so you can roll without dropping in-flight
  deliveries.
  """
  @spec rotate_secret(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, RotatedWebhookSecret.t()} | {:error, Nombaone.Error.t()}
  def rotate_secret(client, id, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path: "/webhooks/#{encode_segment(id)}/rotate-secret",
        body: %{},
        options: opts
      },
      RotatedWebhookSecret
    )
  end

  @doc "Raising variant of `rotate_secret/3`."
  @spec rotate_secret!(Nombaone.Client.t(), String.t(), keyword()) :: RotatedWebhookSecret.t()
  def rotate_secret!(client, id, opts \\ []), do: unwrap!(rotate_secret(client, id, opts))
end

defmodule Nombaone.WebhookEndpoints.Deliveries do
  @moduledoc "Deliveries under a webhook endpoint: inspect and replay."

  use Nombaone.Resource

  alias Nombaone.WebhookDelivery

  @doc "List an endpoint's deliveries, newest first. Filters: `:status`, `:event_type`, `:endpoint`, `:limit`, `:cursor`."
  @spec list(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, endpoint_id, params \\ %{}, opts \\ []) do
    API.list(
      client,
      %{
        method: :get,
        path: "/webhooks/#{encode_segment(endpoint_id)}/deliveries",
        query: params,
        options: opts
      },
      WebhookDelivery
    )
  end

  @doc "Raising variant of `list/4`."
  @spec list!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, endpoint_id, params \\ %{}, opts \\ []),
    do: unwrap!(list(client, endpoint_id, params, opts))

  @doc "Retrieve one delivery."
  @spec retrieve(Nombaone.Client.t(), String.t(), String.t(), keyword()) ::
          {:ok, WebhookDelivery.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, endpoint_id, delivery_id, opts \\ []) do
    API.request(
      client,
      %{
        method: :get,
        path:
          "/webhooks/#{encode_segment(endpoint_id)}/deliveries/#{encode_segment(delivery_id)}",
        options: opts
      },
      WebhookDelivery
    )
  end

  @doc "Raising variant of `retrieve/4`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), String.t(), keyword()) :: WebhookDelivery.t()
  def retrieve!(client, endpoint_id, delivery_id, opts \\ []),
    do: unwrap!(retrieve(client, endpoint_id, delivery_id, opts))

  @doc """
  Redeliver a past delivery. The **original event id is kept**, so a receiver
  that dedupes on `event.id` correctly treats it as already-seen.
  """
  @spec replay(Nombaone.Client.t(), String.t(), String.t(), keyword()) ::
          {:ok, WebhookDelivery.t()} | {:error, Nombaone.Error.t()}
  def replay(client, endpoint_id, delivery_id, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path:
          "/webhooks/#{encode_segment(endpoint_id)}/deliveries/#{encode_segment(delivery_id)}/replay",
        body: %{},
        options: opts
      },
      WebhookDelivery
    )
  end

  @doc "Raising variant of `replay/4`."
  @spec replay!(Nombaone.Client.t(), String.t(), String.t(), keyword()) :: WebhookDelivery.t()
  def replay!(client, endpoint_id, delivery_id, opts \\ []),
    do: unwrap!(replay(client, endpoint_id, delivery_id, opts))
end

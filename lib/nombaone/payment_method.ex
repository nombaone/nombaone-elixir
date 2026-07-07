defmodule Nombaone.PaymentMethod do
  @moduledoc """
  How a customer pays. Card and mandate are **pull** rails (the engine
  initiates the debit); a virtual account is the **push** rail (the customer
  sends a transfer and the engine matches it). Never contains a PAN or token.

  `kind` is one of `card`, `mandate`, `virtual_account`; `status` one of
  `setup_pending`, `consent_pending`, `active`, `removed`, `expired`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :customer_id,
      :kind,
      :status,
      :is_default,
      :brand,
      :last4,
      :exp_month,
      :exp_year,
      :mode,
      :created_at,
      :updated_at
    ]
end

defmodule Nombaone.CheckoutSetup do
  @moduledoc """
  A hosted-checkout handoff: send the customer to `checkout_link`, the
  PCI-scoped hosted page where they enter their card.
  """
  use Nombaone.Model, fields: [:domain, :reference, :checkout_link]
end

defmodule Nombaone.VirtualAccount do
  @moduledoc "A dedicated NUBAN the customer pushes bank transfers to."
  use Nombaone.Model,
    fields: [:domain, :reference, :bank_name, :account_number, :account_name, :account_ref]
end

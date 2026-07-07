defmodule Nombaone.Settlement do
  @moduledoc """
  The integer-kobo split of one collection into platform fee + tenant share.

  `status` is one of `pending`, `settled`, `reconciled`, `failed`, `refunded`.
  `platform_fee_in_kobo` is non-refundable.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :invoice_reference,
      :sub_account_ref,
      :split_reference,
      :merchant_tx_ref,
      :gross_in_kobo,
      :platform_fee_in_kobo,
      :net_to_tenant_in_kobo,
      :status,
      :created_at
    ]
end

defmodule Nombaone.Refund do
  @moduledoc """
  A refund of a settlement's tenant share (the platform fee stays). `status` is
  one of `pending`, `ledger_only`, `succeeded`, `failed`. Amounts integer kobo.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :settlement_reference,
      :sub_account_ref,
      :amount_in_kobo,
      :status,
      :provider_reference,
      :created_at
    ]
end

defmodule Nombaone.Payout do
  @moduledoc """
  A withdrawal of settled funds to your bank account. `status` is one of
  `pending`, `ledger_posted`, `succeeded`, `failed`. Amounts integer kobo.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :sub_account_ref,
      :amount_in_kobo,
      :bank_code,
      :account_number,
      :resolved_account_name,
      :status,
      :provider_reference,
      :failure_reason,
      :created_at
    ]
end

defmodule Nombaone.Escrow do
  @moduledoc """
  Your escrow lock and what is actually withdrawable right now. All amounts
  integer kobo (₦1.00 = 100).
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :locked_in_kobo,
      :since,
      :balance_in_kobo,
      :min_withdrawable_in_kobo,
      :available_in_kobo
    ]
end

defmodule Nombaone.MandateSetup do
  @moduledoc """
  What mandate creation hands back — consent is still pending at this point.

  Relay `consent_instruction` to the customer to authorize the debit; the
  mandate activates asynchronously once their bank confirms. `status` starts
  `consent_pending`.
  """
  use Nombaone.Model,
    fields: [:domain, :reference, :mandate_ref, :status, :consent_instruction]
end

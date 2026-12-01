# SPDX-FileCopyrightText: 2024 ash_sql contributors <https://github.com/ash-project/ash_sql/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshSqlTest do
  @moduledoc false
  use ExUnit.Case, async: true
  doctest AshSql

  defmodule Resource do
    use Ash.Resource, domain: nil, validate_domain_inclusion?: false
  end

  defmodule TenantResource do
    use Ash.Resource, domain: nil, validate_domain_inclusion?: false

    multitenancy do
      strategy(:context)
    end
  end

  defmodule SqlImplementation do
    def schema(_resource), do: "public"
  end

  describe "repo_opts" do
    test "keeps the five-argument API" do
      assert AshSql.repo_opts(nil, SqlImplementation, nil, nil, Resource) == [prefix: "public"]
    end

    test "adds observability options alongside the tenant prefix and timeout" do
      context = %{
        data_layer: %{
          repo_opts: [
            telemetry_event: [:custom, :query],
            telemetry_options: [tag: :test],
            log: false
          ]
        }
      }

      assert AshSql.repo_opts(nil, SqlImplementation, 250, "tenant", TenantResource, context) ==
               [
                 timeout: 250,
                 prefix: "tenant",
                 telemetry_event: [:custom, :query],
                 telemetry_options: [tag: :test],
                 log: false
               ]
    end

    test "preserves an explicit nil telemetry event" do
      context = %{data_layer: %{repo_opts: [telemetry_event: nil]}}

      assert AshSql.repo_opts(nil, SqlImplementation, nil, nil, Resource, context) ==
               [prefix: "public", telemetry_event: nil]
    end

    test "rejects options outside the allowlist" do
      for key <- [:prefix, :timeout, :query_cache, :unknown] do
        context = %{data_layer: %{repo_opts: [{key, false}]}}

        assert_raise ArgumentError,
                     "unsupported option #{inspect(key)} in context.data_layer.repo_opts",
                     fn ->
                       AshSql.repo_opts(
                         nil,
                         SqlImplementation,
                         250,
                         "tenant",
                         TenantResource,
                         context
                       )
                     end
      end
    end

    test "rejects duplicate options" do
      opts = [telemetry_event: nil, telemetry_event: [:custom]]
      context = %{data_layer: %{repo_opts: opts}}

      assert Keyword.validate(opts, [:telemetry_event]) == {:error, [:telemetry_event]}

      assert_raise ArgumentError,
                   "duplicate option :telemetry_event in context.data_layer.repo_opts",
                   fn ->
                     AshSql.repo_opts(nil, SqlImplementation, nil, nil, Resource, context)
                   end
    end

    test "requires a keyword list" do
      for opts <- [nil, %{log: false}, ["log"], [{"log", false}]] do
        context = %{data_layer: %{repo_opts: opts}}

        assert_raise ArgumentError, "context.data_layer.repo_opts must be a keyword list", fn ->
          AshSql.repo_opts(nil, SqlImplementation, nil, nil, Resource, context)
        end
      end
    end
  end
end

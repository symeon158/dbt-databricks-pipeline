{#
    Generates one boolean column per value, true when the array column contains it.

    Args:
        array_column: an array<string> column (or expression) to search.
        values: list of strings to look for. Matching is exact and case-sensitive.
        prefix: prefix for the generated column names (default 'has_').

    Column names use dbt_utils.slugify: lowercased, spaces/dashes become underscores,
    and any other non-alphanumeric characters are dropped:
        "Paid time off"   -> has_paid_time_off
        "401(k) matching" -> has__401k_matching

    Example:
        select
            job_id,
            {{ array_contains_flags('job_extensions', ['Health insurance', 'Paid time off']) }}
        from ...
#}
{% macro array_contains_flags(array_column, values, prefix='has_') -%}
    {%- for value in values %}
    coalesce(array_contains({{ array_column }}, '{{ value | replace("'", "''") }}'), false) as {{ prefix }}{{ dbt_utils.slugify(value) }}
    {%- if not loop.last %},{% endif %}
    {%- endfor %}
{%- endmacro %}

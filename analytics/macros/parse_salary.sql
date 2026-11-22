{#
    Splits a salary text column into structured columns.

    Handles values like:
        "70K–120K a year"        -> 70000, 120000, 95000, year, USD
        "£28K–£38K a year"       -> 28000, 38000, 33000, year, GBP
        "ZAR 900K–ZAR 1.2M a year"
        "99,461–128,329 a year"
        "46.07–77.40 an hour"
        "30 an hour"             -> min = max = avg = 30
    Empty or unparseable values give nulls.

    Columns produced (comma separated, no trailing comma):
        salary_min, salary_max, salary_avg  decimal(18, 2), in the posting's own currency and period
        salary_period                       'year' | 'month' | 'week' | 'day' | 'hour'
        salary_currency                     ISO code; values without a prefix are assumed to be USD

    Example:
        select
            job_salary,
            {{ parse_salary('job_salary') }},
            ...
#}

{#- Turns one side of the range, e.g. "£1.5M" or "99,461", into a number. Suffixes: K, M, B, T. -#}
{% macro _salary_amount(text) -%}
    (
        try_cast(regexp_replace(regexp_extract({{ text }}, '([0-9][0-9.,]*)', 1), ',', '') as decimal(18, 2))
        * case regexp_extract({{ text }}, '[0-9][0-9.,]*\\s*([KMBT])', 1)
            when 'K' then 1000
            when 'M' then 1000000
            when 'B' then 1000000000
            when 'T' then 1000000000000
            else 1
          end
    )
{%- endmacro %}

{% macro parse_salary(column) -%}
    {#- Currency symbols seen in the data, mapped to ISO codes. Prefixes that are already codes pass through. -#}
    {%- set currency_symbols = {
        '£': 'GBP',
        '€': 'EUR',
        '₹': 'INR',
        '₱': 'PHP',
        '¥': 'JPY',
        '₩': 'KRW',
        '₫': 'VND',
        '₪': 'ILS',
        'CA$': 'CAD',
        'A$': 'AUD',
        'NZ$': 'NZD',
        'HK$': 'HKD',
        'NT$': 'TWD',
        'MX$': 'MXN',
        'EC$': 'XCD',
        'R$': 'BRL',
        'CN¥': 'CNY',
    } -%}

    {#- Range text without the period, e.g. "£28K–£38K"; null when the column is empty. -#}
    {%- set salary_range = "regexp_replace(nullif(trim(" ~ column ~ "), ''), '\\\\s+an?\\\\s+[a-z]+$', '')" -%}
    {%- set low_side = "split(" ~ salary_range ~ ", '–')[0]" -%}
    {%- set high_side = "coalesce(try_element_at(split(" ~ salary_range ~ ", '–'), 2), " ~ low_side ~ ")" -%}
    {%- set currency_prefix = "trim(regexp_extract(" ~ salary_range ~ ", '^([^0-9]*)', 1))" -%}

    {{ _salary_amount(low_side) }} as salary_min,
    {{ _salary_amount(high_side) }} as salary_max,
    cast(({{ _salary_amount(low_side) }} + {{ _salary_amount(high_side) }}) / 2 as decimal(18, 2)) as salary_avg,
    nullif(regexp_extract(trim({{ column }}), '\\s+an?\\s+([a-z]+)$', 1), '') as salary_period,
    {#- An empty column gives a null prefix, which falls through to else -> null. -#}
    case {{ currency_prefix }}
        when '' then 'USD'
        {%- for symbol, code in currency_symbols.items() %}
        when '{{ symbol }}' then '{{ code }}'
        {%- endfor %}
        else {{ currency_prefix }}
    end as salary_currency
{%- endmacro %}

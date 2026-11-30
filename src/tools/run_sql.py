# Databricks notebook source
# MAGIC %md
# MAGIC # Run a SQL file
# MAGIC
# MAGIC Runs every statement in a `.sql` file (or every `.sql` file in a folder, in name order),
# MAGIC after replacing `${catalog}`, `${silver_schema}`, `${gold_schema}`, `${platinum_schema}`,
# MAGIC `${ops_schema}` and `${sources}` with this task's parameters. The pipelines use the same
# MAGIC names, so a query reads the same in a pipeline file, a job task, and this notebook.
# MAGIC
# MAGIC - Statements end with `;` at the end of a line.
# MAGIC - A file can have `-- @change` and `-- @check` sections. `section` picks one; `all` runs the
# MAGIC   whole file.
# MAGIC - A `SELECT` is collected and shown, so `raise_error()` in a check fails the task.

# COMMAND ----------

import os
import re

NAMES = ["catalog", "silver_schema", "gold_schema", "platinum_schema", "ops_schema", "sources"]
for name in NAMES + ["sql_file", "section"]:
    dbutils.widgets.text(name, "all" if name == "section" else "")

values = {name: dbutils.widgets.get(name) for name in NAMES}
section = dbutils.widgets.get("section").strip().lower() or "all"
path = dbutils.widgets.get("sql_file")
if path and not path.startswith("/Workspace"):
    path = "/Workspace" + path

files = sorted(f"{path}/{f}" for f in os.listdir(path) if f.endswith(".sql")) if os.path.isdir(path) else [path]
print("files:", files, "| section:", section)

# COMMAND ----------


def pick_section(text, section):
    if section == "all":
        return text
    parts = re.split(r"(?im)^--\s*@(change|check)\s*$", text)
    found = {parts[i].lower(): parts[i + 1] for i in range(1, len(parts), 2)}
    if section not in found:
        raise ValueError(f"No '-- @{section}' section in the file")
    return found[section]


def statements(text):
    for chunk in re.split(r";[ \t]*$", text, flags=re.M):
        code = "\n".join(line for line in chunk.splitlines() if not line.strip().startswith("--")).strip()
        if code:
            yield chunk.strip()


def substitute(text):
    for name, value in values.items():
        text = text.replace("${" + name + "}", value)
    left = sorted(set(re.findall(r"\$\{(\w+)\}", text)))
    if left:
        raise ValueError(f"No parameter for: {left}")
    return text


# COMMAND ----------

for f in files:
    sql = substitute(pick_section(open(f).read(), section))
    for stmt in statements(sql):
        first = re.sub(r"(?s)^(\s*--[^\n]*\n)*", "", stmt).lstrip().split(None, 1)[0].upper()
        print(f"-- {os.path.basename(f)}: {first} ...")
        df = spark.sql(stmt)
        if first in ("SELECT", "WITH", "SHOW", "DESCRIBE", "EXPLAIN"):
            rows = df.collect()
            display(df) if rows else print("(no rows)")

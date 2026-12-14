#!/usr/bin/env python3
"""Recompute report arithmetic only; never launch the app or read user data."""
import ast
import json
import math
import operator
from pathlib import Path

OPS = {
    ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul,
    ast.Div: operator.truediv, ast.FloorDiv: operator.floordiv,
    ast.Pow: operator.pow, ast.Mod: operator.mod,
}
CALLS = {"ceil": math.ceil, "floor": math.floor, "min": min, "max": max, "log": math.log}


def calculate(expression, variables):
    def visit(node):
        if isinstance(node, ast.Expression):
            return visit(node.body)
        if isinstance(node, ast.Constant) and type(node.value) in (int, float):
            return node.value
        if isinstance(node, ast.Name) and node.id in variables:
            return variables[node.id]
        if isinstance(node, ast.BinOp) and type(node.op) in OPS:
            return OPS[type(node.op)](visit(node.left), visit(node.right))
        if isinstance(node, ast.UnaryOp) and isinstance(node.op, (ast.USub, ast.UAdd)):
            value = visit(node.operand)
            return -value if isinstance(node.op, ast.USub) else value
        if (isinstance(node, ast.Call) and isinstance(node.func, ast.Name)
                and node.func.id in CALLS and not node.keywords):
            return CALLS[node.func.id](*(visit(arg) for arg in node.args))
        raise ValueError(f"Unsupported report arithmetic: {ast.dump(node)}")
    return visit(ast.parse(expression, mode="eval"))


def main():
    root = Path(__file__).resolve().parent
    data = json.loads((root / "SCALING.json").read_text())
    results = []
    for case in data["cases"]:
        for check in case["checks"]:
            actual = calculate(check["expression"], case["inputs"])
            # Decimal literals such as 0.3 are binary float approximations.
            # This checks illustrative real-arithmetic formulas, not Swift loops.
            passed = (actual == check["expected"] if isinstance(actual, int)
                      else math.isclose(actual, check["expected"], rel_tol=1e-12, abs_tol=1e-9))
            results.append({
                "case": case["id"], **check, "actual": actual,
                "passed": passed,
            })
    output = {
        "kind": "static_arithmetic_not_runtime_benchmark",
        "float_tolerance": {"relative": 1e-12, "absolute": 1e-9},
        "cases": len(data["cases"]), "checks": len(results),
        "passed": all(item["passed"] for item in results), "results": results,
    }
    (root / "ARITHMETIC-RESULTS.json").write_text(
        json.dumps(output, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({key: value for key, value in output.items() if key != "results"}))
    if not output["passed"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

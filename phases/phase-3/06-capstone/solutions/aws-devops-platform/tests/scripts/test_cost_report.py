"""cost_report.py (3.6), tested without AWS: the aws() helper is replaced by a fake that answers from a table."""
import importlib.util
import pathlib
from datetime import date

import pytest

SCRIPT = pathlib.Path(__file__).resolve().parents[2] / "scripts" / "cost_report.py"
spec = importlib.util.spec_from_file_location("cost_report", SCRIPT)
cost_report = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cost_report)


def fake_aws(answers: dict):
    """Return an aws() stand-in: the first word pair of the command picks the answer; region-specific
    answers are keyed (command, region). Anything not in the table answers 'nothing found'."""
    def _aws(*args, region=None):
        key = " ".join(args[:2])
        if (key, region) in answers:
            return answers[(key, region)]
        return answers.get(key, [])
    return _aws


def test_default_start_is_the_first_of_this_month():
    assert cost_report.default_start(date(2026, 12, 16)) == "2026-12-01"


def test_default_start_on_the_first_uses_last_month():
    assert cost_report.default_start(date(2026, 12, 1)) == "2026-11-01"
    assert cost_report.default_start(date(2027, 1, 1)) == "2026-12-01"


def test_cost_by_tag_adds_up_months(monkeypatch):
    answer = {"ResultsByTime": [
        {"Groups": [{"Keys": ["env$dev"], "Metrics": {"UnblendedCost": {"Amount": "1.50"}}},
                    {"Keys": ["env$"], "Metrics": {"UnblendedCost": {"Amount": "0.25"}}}]},
        {"Groups": [{"Keys": ["env$dev"], "Metrics": {"UnblendedCost": {"Amount": "0.50"}}}]},
    ]}
    monkeypatch.setattr(cost_report, "aws", fake_aws({"ce get-cost-and-usage": answer}))
    assert cost_report.cost_by_tag("env", "2026-11-01", "2026-12-16") == {"env$dev": 2.0, "env$": 0.25}


def test_leftovers_clean_account(monkeypatch, capsys):
    monkeypatch.setattr(cost_report, "aws", fake_aws({
        "ec2 describe-regions": ["us-east-1", "us-west-2"],
        "resourcegroupstaggingapi get-resources": [
            {"arn": "arn:aws:ecr:us-east-1:111122223333:repository/aws-devops-platform",
             "tags": [{"Key": "course", "Value": "aws-devops-platform"}, {"Key": "phase", "Value": "1"}]},
            {"arn": "arn:aws:ecs:us-east-1:111122223333:task-definition/orders-dev:7",
             "tags": [{"Key": "env", "Value": "dev"}, {"Key": "phase", "Value": "2"}]},
        ],
    }))
    assert cost_report.leftovers_mode("us-east-1") == 0
    assert "nothing left that bills, in 2 regions" in capsys.readouterr().out


def test_leftovers_finds_tagged_and_untagged(monkeypatch, capsys):
    monkeypatch.setattr(cost_report, "aws", fake_aws({
        "ec2 describe-regions": ["us-east-1", "us-west-2"],
        "resourcegroupstaggingapi get-resources": [
            {"arn": "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/app/orders-staging-alb/abc",
             "tags": [{"Key": "env", "Value": "staging"}, {"Key": "phase", "Value": "3"}]},
        ],
        ("ec2 describe-addresses", "us-west-2"): ["203.0.113.17"],        # 2.9's hidden leftover
        ("elb describe-load-balancers", "us-east-1"): ["a1b2c3"],         # an EKS Classic LB (3.4)
    }))
    assert cost_report.leftovers_mode("us-east-1") == 1
    out = capsys.readouterr().out
    assert "tagged env=staging" in out
    assert "us-west-2 elastic-ip 203.0.113.17" in out
    assert "us-east-1 classic-load-balancer a1b2c3" in out


def test_an_aws_error_exits_2_not_0(monkeypatch, capsys):
    def broken(*args, region=None):
        raise cost_report.AwsError("ExpiredToken")
    monkeypatch.setattr(cost_report, "aws", broken)
    assert cost_report.main(["--leftovers"]) == 2
    assert "ExpiredToken" in capsys.readouterr().err


def test_kept_hosted_zone_is_listed_not_counted(monkeypatch, capsys):
    monkeypatch.setattr(cost_report, "aws", fake_aws({
        "ec2 describe-regions": ["us-east-1"],
        "route53 list-hosted-zones": ["example.click."],
    }))
    assert cost_report.leftovers_mode("us-east-1") == 0
    out = capsys.readouterr().out
    assert "kept on purpose: hosted zone example.click." in out
    assert "and the hosted zone(s) above" in out


def test_untaggable_dashboard_and_running_ip_are_found(monkeypatch, capsys):
    monkeypatch.setattr(cost_report, "aws", fake_aws({
        "ec2 describe-regions": ["us-east-1"],
        ("cloudwatch list-dashboards", "us-east-1"): ["orders-staging"],
        ("ec2 describe-network-interfaces", "us-east-1"): ["eni-0abc"],
    }))
    assert cost_report.leftovers_mode("us-east-1") == 1
    out = capsys.readouterr().out
    assert "us-east-1 dashboard orders-staging" in out
    assert "us-east-1 public-ipv4 eni-0abc" in out

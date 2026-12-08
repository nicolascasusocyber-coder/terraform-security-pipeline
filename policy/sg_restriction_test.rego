package main

import rego.v1

_sg(rules) := {"resource_changes": [{
    "mode": "managed",
    "type": "aws_security_group",
    "address": "aws_security_group.demo",
    "change": {"after": {"ingress": rules}},
}]}

test_public_ssh_is_flagged if {
    findings := deny with input as _sg([{"protocol": "tcp", "from_port": 22, "to_port": 22, "cidr_blocks": ["0.0.0.0/0"]}])
    some f in findings
    startswith(f, "PUBLIC_SSH")
}

test_public_rdp_is_flagged if {
    findings := deny with input as _sg([{"protocol": "tcp", "from_port": 3389, "to_port": 3389, "cidr_blocks": ["0.0.0.0/0"]}])
    some f in findings
    startswith(f, "PUBLIC_INGRESS")
}

test_public_postgres_over_ipv6_is_flagged if {
    findings := deny with input as _sg([{"protocol": "tcp", "from_port": 5432, "to_port": 5432, "ipv6_cidr_blocks": ["::/0"]}])
    some f in findings
    startswith(f, "PUBLIC_INGRESS")
}

test_all_protocol_public_is_flagged if {
    findings := deny with input as _sg([{"protocol": "-1", "from_port": 0, "to_port": 0, "cidr_blocks": ["0.0.0.0/0"]}])
    count({f | some f in findings; startswith(f, "PUBLIC")}) > 0
}

test_vpc_scoped_ssh_is_allowed if {
    findings := deny with input as _sg([{"protocol": "tcp", "from_port": 22, "to_port": 22, "cidr_blocks": ["10.42.0.0/16"]}])
    count({f | some f in findings; startswith(f, "PUBLIC")}) == 0
}

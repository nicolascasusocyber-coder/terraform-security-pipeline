package main

import rego.v1

planned_resource contains resource if {
    some resource in input.resource_changes
    resource.mode == "managed"
    is_object(resource.change.after)
}

deny contains "PLAN_FORMAT expected Terraform plan JSON with resource_changes" if {
    not is_array(object.get(input, "resource_changes", null))
}

# Public SSH keeps its own marker and ISO mapping: it is the most common and most
# abused public exposure, and the negative test asserts on it by name.
deny contains msg if {
    resource := planned_resource[_]
    some ingress in ingress_rules(resource)
    port_in_range(ingress, 22)
    some cidr in public_sources(ingress)
    msg := sprintf("PUBLIC_SSH %s allows SSH from %s (ISO 27001 A.8.20 mapping)", [resource.address, cidr])
}

# Any other sensitive admin or database port open to the whole internet. Without this
# the policy only covered SSH, so a security group opening RDP or PostgreSQL to
# 0.0.0.0/0 would have passed. These are the ports most often left exposed by mistake.
sensitive_ports := {23: "Telnet", 1433: "MSSQL", 3306: "MySQL", 3389: "RDP",
                    5432: "PostgreSQL", 6379: "Redis", 9200: "Elasticsearch", 27017: "MongoDB"}

deny contains msg if {
    resource := planned_resource[_]
    some ingress in ingress_rules(resource)
    some port, name in sensitive_ports
    port_in_range(ingress, port)
    some cidr in public_sources(ingress)
    msg := sprintf("PUBLIC_INGRESS %s exposes %s (port %d) to %s (ISO 27001 A.8.20 mapping)", [resource.address, name, port, cidr])
}

ingress_rules(resource) := resource.change.after.ingress if resource.type == "aws_security_group"

ingress_rules(resource) := [resource.change.after] if resource.type == "aws_vpc_security_group_ingress_rule"

ingress_rules(resource) := [resource.change.after] if {
    resource.type == "aws_security_group_rule"
    resource.change.after.type == "ingress"
}

# protocol "-1"/"all" opens every port; "tcp"/"6" opens the stated from_port..to_port range.
port_in_range(rule, _) if {
    object.get(rule, "ip_protocol", object.get(rule, "protocol", "")) in {"-1", "all"}
}

port_in_range(rule, port) if {
    object.get(rule, "ip_protocol", object.get(rule, "protocol", "")) in {"tcp", "6"}
    rule.from_port <= port
    rule.to_port >= port
}

public_sources(rule) := sources if {
    public_cidrs := {"0.0.0.0/0", "::/0"}
    inline_sources := {cidr |
        some field in {"cidr_blocks", "ipv6_cidr_blocks"}
        some cidr in object.get(rule, field, [])
        cidr in public_cidrs
    }
    standalone_sources := {cidr |
        some field in {"cidr_ipv4", "cidr_ipv6"}
        cidr := object.get(rule, field, "")
        cidr in public_cidrs
    }
    sources := inline_sources | standalone_sources
}

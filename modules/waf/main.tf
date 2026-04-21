resource "aws_wafv2_web_acl" "this" {
  name  = "${var.name_prefix}-waf"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.name_prefix}-waf"
    sampled_requests_enabled   = true
  }

  tags = var.tags

  rule {
  name     = "allow-create-user-api"
  priority = 0   # shift others +1 if needed

  action {
    allow {}
  }

  statement {
    byte_match_statement {
      search_string = "/api/users/customer-users/"

      field_to_match {
        uri_path {}
      }

      positional_constraint = "EXACTLY"

      text_transformation {
        priority = 0
        type     = "NONE"
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "allow-create-user-api"
    sampled_requests_enabled   = true
  }
}

  rule {
  name     = "allow-report-template-api"
  priority = 1

  action {
    allow {}
  }

  statement {
    byte_match_statement {
      search_string = "/api/customer/report-templates/apply-to-location/"

      field_to_match {
        uri_path {}
      }

      positional_constraint = "EXACTLY"

      text_transformation {
        priority = 1
        type     = "NONE"
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "allow-report-template-api"
    sampled_requests_enabled   = true
  }
}

  rule {
  name     = "AWSManagedCommonRules"
  priority = 2

  override_action {
    none {}
  }

  statement {
    managed_rule_group_statement {
      name        = "AWSManagedRulesCommonRuleSet"
      vendor_name = "AWS"

      rule_action_override {
  name = "SizeRestrictions_QUERYSTRING"

  action_to_use {
    allow {}
  }
}

rule_action_override {
  name = "SizeRestrictions_BODY"

  action_to_use {
    allow {}
  }
}
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "commonRules"
    sampled_requests_enabled   = true
  }
}

  rule {
    name     = "AWSManagedSQLiRules"
    priority = 3

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "sqliRules"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "AWSManagedBadInputs"
    priority = 4

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "badInputs"
      sampled_requests_enabled   = true
    }
  }
}
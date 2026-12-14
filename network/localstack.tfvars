# Used with: make local-apply STACK=network
# LocalStack accepts the VPC, subnet, route, NAT and endpoint APIs, but nothing
# actually routes, so this checks the Terraform, not the network.
project              = "platform-lab"
region               = "ap-southeast-2"
nat_mode             = "single"
enable_flow_logs     = true
enable_test_instance = false # the AL2023 SSM parameter doesn't exist on LocalStack

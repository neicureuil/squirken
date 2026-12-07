//! A workflow file's manual-run trigger (`on.workflow_dispatch`) and its inputs.

use yaml_rust2::{Yaml, YamlLoader};

use super::{InputKind, WorkflowInput};

/// The inputs a workflow asks for when run by hand; `None` when it can't be (no `workflow_dispatch`).
pub(super) fn parse_inputs(text: &str) -> Option<Vec<WorkflowInput>> {
    let doc = YamlLoader::load_from_str(text).ok()?.into_iter().next()?;
    let dispatch = match &doc["on"] {
        Yaml::String(event) => return (event == "workflow_dispatch").then(Vec::new),
        Yaml::Array(events) => {
            return events.iter().any(|e| e.as_str() == Some("workflow_dispatch")).then(Vec::new);
        }
        Yaml::Hash(events) => events.get(&Yaml::String("workflow_dispatch".into()))?,
        _ => return None,
    };
    let Some(inputs) = dispatch["inputs"].as_hash() else { return Some(Vec::new()) };
    Some(inputs.iter().filter_map(|(name, spec)| input(name.as_str()?, spec)).collect())
}

fn input(name: &str, spec: &Yaml) -> Option<WorkflowInput> {
    let kind = match spec["type"].as_str().unwrap_or("string") {
        "boolean" => InputKind::Boolean,
        "number" => InputKind::Number,
        "environment" => InputKind::Environment,
        "choice" => InputKind::Choice(spec["options"].as_vec()?.iter().filter_map(scalar).collect()),
        _ => InputKind::Text,
    };
    Some(WorkflowInput {
        name: name.to_string(),
        description: scalar(&spec["description"]).unwrap_or_default(),
        kind,
        default: scalar(&spec["default"]).unwrap_or_default(),
        required: spec["required"].as_bool().unwrap_or(false),
    })
}

/// A scalar as text (`default: true`, `default: 3`).
fn scalar(value: &Yaml) -> Option<String> {
    match value {
        Yaml::String(s) | Yaml::Real(s) => Some(s.clone()),
        Yaml::Integer(n) => Some(n.to_string()),
        Yaml::Boolean(b) => Some(b.to_string()),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_workflow_without_a_manual_trigger_has_no_inputs() {
        assert_eq!(parse_inputs("on: push\njobs: {}"), None);
        assert_eq!(parse_inputs("on: [push, pull_request]"), None);
        assert_eq!(parse_inputs("on:\n  push:\n    branches: [main]"), None);
        assert_eq!(parse_inputs("not: [valid"), None);
    }

    #[test]
    fn a_bare_manual_trigger_has_no_inputs() {
        assert_eq!(parse_inputs("on: workflow_dispatch"), Some(vec![]));
        assert_eq!(parse_inputs("on: [push, workflow_dispatch]"), Some(vec![]));
        assert_eq!(parse_inputs("on:\n  workflow_dispatch:\n  push:"), Some(vec![]));
    }

    #[test]
    fn inputs_keep_their_kind_default_and_order() {
        let yaml = r#"
on:
  workflow_dispatch:
    inputs:
      target:
        description: Where to deploy
        type: choice
        options: [staging, production]
        default: staging
        required: true
      dry_run:
        type: boolean
        default: true
      count:
        type: number
        default: 3
      note:
        description: Free text
"#;
        let inputs = parse_inputs(yaml).unwrap();
        let names: Vec<&str> = inputs.iter().map(|i| i.name.as_str()).collect();
        assert_eq!(names, ["target", "dry_run", "count", "note"]);
        assert_eq!(inputs[0].kind, InputKind::Choice(vec!["staging".into(), "production".into()]));
        assert_eq!((inputs[0].default.as_str(), inputs[0].required), ("staging", true));
        assert_eq!((inputs[1].kind.clone(), inputs[1].default.as_str()), (InputKind::Boolean, "true"));
        assert_eq!((inputs[2].kind.clone(), inputs[2].default.as_str()), (InputKind::Number, "3"));
        let note = &inputs[3];
        assert_eq!((note.kind.clone(), note.description.as_str(), note.required), (InputKind::Text, "Free text", false));
    }
}

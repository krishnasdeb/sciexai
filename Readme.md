- This code is the main dart file to built a flutter chatbot for explanation of scientific concepts for computer scientists. 

The code consists of 4 parts, 
- the basic UI for the app layout
    - it consists the chat screen
    - the message bubble for entering the question and other chat texts
    - there is also a loading bubble which indicates that the bot is thinking on it
- the api calls to the LLM models
    - 2 LLMs have been called here, the GPT-4 model and Claude sonnet 4
- the prompt layer for the LLMs
    - the api calls are prompt engineered specifically to fit the goals of sciexai
    - the focus is mainly on 2 parts, the science should be simplified but not overly simplified
    - the answers should be connected to ML/AI concepts
- the hallucination mitigation functionalities
    - 3 functionalities have been implemented for hallucination
    - the flag option for peer review, which gives 4 options for reason of flag
    - log the flag reason in a google sheet
    - multi model option, which calls both the models for cross reference
    - in our prompt, we also mentioned the model to provide references and sources of claim

- for running, the system should have android studio/vscode and flutter installed and in path
- Initialize a new flutter project in android studio and replace this main.dart in place of existing main.dart
- paste your own api keys for claude and gpt in the keys section
- for now this app will only run in android phones, so first the phone need to be set to the developer mode and usb debugging allowed 
- connect the phone with usb cable to the computer and allow usb debugging 
- run this command in terminal  ~/flutter/bin/flutter run
- the app should be running in phone

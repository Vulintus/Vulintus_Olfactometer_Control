/* 

  Olfactometer_V1_1.ino
  
  copyright 2014, Vulintus, Inc.

  Licensed under the Vulintus Noncommercial Repository License 1.0.
  See the LICENSE file in the repository root.
  Commercial use is prohibited without prior written permission from
  Vulintus, Inc.
  
  UPDATE LOG:
    2014-08-13 - Drew Sloan - Sketch first created, adapted from
                              Olfactometer_V1_0.ino.

*/


#include <EEPROM.h>                                                         //Include the EEPROM Library in this sketch.

//General use variables//
byte mode[102];                                                             //Initialize a byte array to control reading commands from the serial port.
unsigned int i, j, b, val;                                                  //Initialize generic variables for use in loops and if statements.
unsigned long byteA, byteB, byteC;                                          //Initialize unsigned integer variables for reading in 32-bit integers.
int eeprom_address;                                                         //Initialize an integer variable to specify an address in the EEPROM.
boolean debug = 0;                                                          //Create a boolean variable to control when the program runs in debug mode.

//Variables for odor delivery//
byte queue[100];                                                            //Initialize a byte array to hold the odor sequence for as many as 50 odors.
byte num_odors = 0;                                                         //Initialize a byte variable to keep track of the number of odors.
byte cur_odor = 0;                                                          //Initialize a byte variable to keep track of the current odor number in the sequence.
unsigned long odor_delay = 1000;                                            //Set the delay from the trigger to the start of odor presentation.
unsigned long odor_dur = 2000;                                              //Set the odor duration, in milliseconds.
unsigned long odor_isi = 4000;                                              //Set the onset-to-onset inter-odor interval, in milliseconds.
boolean enable = 0;                                                         //Initialize a boolean variable to control odor presentation.
byte mux_enable[] = {13,9,5,47,55};                                         //Create a 5-element byte array to store the digital outputs corresponding to each multiplexor's enable input (analog channel A1 = 55).
boolean mux_on[] = {0,0,0,1,1};                                             //Create a 5-element boolean array to control which multiplexors are enabled for a given odor.
byte valves[] = {10,11,12,6,7,8,2,3,4};                                     //Create a 9-element byte array to store the digital outputs corresponding to the 9 bits of the multiplexor code.
boolean ext_trigger_state;                                                  //Initialize a boolean variable to keep track of the previous value of the external trigger input.
unsigned long next_on, next_off;                                            //Initialize two unsigned long integers to control odor timing.
byte trigger_in = 54;                                                       //Set the input for the external trigger input (analog channel A0 = 54).
byte trigger_led = 51;                                                      //Set the digital output connected to the trigger indicator LED.
unsigned long trigger_debounce = 0;                                         //Create an unsigned long integer variable to debounce the external trigger input.
byte debounce = 5;                                                          //Set the external trigger debounce window duration, in milliseconds.
byte trigger_mode = 0;                                                      //Create a variable to control the triggering method for odor trains.

//Variables for behavioral control//
byte digital_ir_pins[] = {24,25,26};                                        //Set the digital inputs corresponding to the digital infrared monitor inputs.
byte analog_ir_pins[] = {10,11,12};                                         //Set the analog inputs corresponding to the analog infrared monitor inputs.
byte feeder_pins[] = {22,23};                                               //Set the digital outputs corresponding to the feeder outputs.
byte stim_pin = 28;                                                         //Set digital output corresponding to the stimulation output.
byte lights_pin = 29;                                                       //Set the digital output corresponding to the cage light output.
unsigned int stim_dur = 5;                                                  //Set the default duration of the stimulator output pulse, in milliseconds.
unsigned int feed_dur = 5;                                                  //Set the default duration of the feeder output pulse, in milliseconds.
unsigned long stim_off = 0;                                                 //Create an unsigned long variables for timing the stimulator output pulse.
unsigned long feed_1_off = 0;                                               //Create an unsigned long variables for timing the feeder #1 pulse.
unsigned long feed_2_off = 0;                                               //Create an unsigned long variables for timing the feeder #2 pulse.


//Initialization function.
void setup() {  
  
//Initialize the odor delivery inputs and outputs.
  for (i = 0; i < sizeof(valves); i++) {                                    //Step through the digital channels for the valves.
    pinMode(valves[i],OUTPUT);                                              //Set each digital pin's mode to OUTPUT.
    digitalWrite(valves[i],LOW);                                            //Set each output low.
  }
  for (i = 0; i < 5; i++) {                                                 //Step through the digital channels for the multiplexor enable inputs.
    pinMode(mux_enable[i],OUTPUT);                                          //Set each digital pin's mode to OUTPUT.
    digitalWrite(mux_enable[i],LOW);                                        //Set each output low.
  }
  pinMode(trigger_in,INPUT);                                                //Set the mode analog pin A0 to a digital INPUT, for use as an external trigger input.
  ext_trigger_state = digitalRead(trigger_in);                              //Grab the initial state of the external trigger input.
  pinMode(trigger_led,OUTPUT);                                              //Set the mode for the digital output pin connected to the trigger indicator LED.
  digitalWrite(trigger_led,LOW);                                            //Set the trigger indicator LED to off.
  
//Initialize the behavior control inputs and outputs.
  for (i = 0; i < sizeof(digital_ir_pins); i++) {                           //Step through the digital channels for the digital IR inputs.
    pinMode(digital_ir_pins[i],INPUT);                                      //Set each digital pin's mode to INPUT.
  }
  for (i = 0; i < sizeof(feeder_pins); i++) {                               //Step through the digital channels for the feeder outputs.
    pinMode(feeder_pins[i],OUTPUT);                                         //Set each digital pin's mode to OUTPUT.
    digitalWrite(feeder_pins[i],LOW);                                       //Set each output low.
  }
  pinMode(stim_pin,OUTPUT);                                                 //Set the mode for the digital output pin connected to the stimulation output.
  digitalWrite(stim_pin,LOW);                                               //Set the stimulation output low.
  pinMode(lights_pin,OUTPUT);                                               //Set the mode for the digital output pin connected to the cage lights relay.
  digitalWrite(lights_pin,LOW);                                             //Set the cage lights output low.
  
  mode[0] = 0;                                                              //Set the first serial read mode to zero to wait for serial line input. 
  Serial.begin(115200);                                                     //Set the baud rate for serial data transmission.
  Serial.println("READY");                                                  //Print "READY" to the serial line to indicate that initialization is complete.
}


//Main Loop.
void loop() {
  if (Serial.available() > 0) {                                             //If there's a new incoming command on the serial line...
    val = Serial.read();                                                    //Read in the first byte of the incoming command.        
    switch (mode[0]) {                                                      //Switch between modes of reading for the different bytes of the serial commands.
      case 0:                                                               //When the mode equals 0, read the first byte of an incoming command.
        
//THE FOLLOWING IF STATEMENTS CREATE A MODE-QUEUE BASED ON THE FIRST CHARACTER OF THE INPUT COMMAND.

        mode[0] = 1;                                                        //Set the first mode to a dummy variable of 1 to force looping through multi-character commands.
        if (val == 65) {                                                    //If the first byte of the incoming command is an "A"...
          Serial.println(222);                                              //Print "222" to the serial line to indicate that the ArdyOlfactometer sketch is loaded.
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 66) {                                               //If the first byte of the incoming command is a "B"...          
          Serial.println(10);                                               //Print "10" to the serial line indicate the version of the ArdyOlfactometer sketch that's loaded.
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 67) {                                               //If the first byte of the incoming command is a "C"...          
          eeprom_address = 0;                                               //The 16-bit integer booth number is stored starting in EEPROM address 0.
          mode[1] = 1;                                                      //Set the first mode to 1 to read the stroed booth number out of the EEPROM.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 68) {                                               //If the first byte of the incoming command is an "D"...
          eeprom_address = 0;                                               //Store the incoming 16-bit integer booth number starting in EEPROM address 0.
          mode[1] = 3;                                                      //Set the first mode to 3 to read the first byte of a 16-bit integer.
          mode[2] = 2;                                                      //Set the second mode to 2 to write the booth number into the EEPROM
          mode[3] = 0;                                                      //Set the third mode to zero to reset and wait for another command.
        }
        else if (val == 69) {                                               //If the first byte of the incoming command is a "E"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Odor duration = ");                               //Write a message to the serial line indicating that the odor duration will follow.
            Serial.print(odor_dur);                                         //Print the odor duration to the serial line.
            Serial.print(" ms.\r\n\n");                                     //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(odor_dur);                                       //Print the current odor duration to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 70) {                                               //If the first byte of the incoming command is an "F"...
          mode[1] = 3;                                                      //Set the first mode to 14 to read the first byte of a 32-bit integer.
          mode[2] = 14;                                                     //Set the second mode to 15 to read the second byte of a 32-bit integer.
          mode[3] = 15;                                                     //Set the third mode to 16 to read the third byte of a 32-bit integer.
          mode[4] = 6;                                                      //Set the fourth mode to 6 to set the odor duration.
          mode[5] = 0;                                                      //Set the fifth mode to zero to reset and wait for another command.
        }   
        else if (val == 71) {                                               //If the first byte of the incoming command is a "G"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Trigger-to-odor-onset delay = ");                 //Write a message to the serial line indicating that the trigger-to-first-odor delay will follow.
            Serial.print(odor_delay);                                       //Print the trigger-to-first-odor delay to the serial line.
            Serial.print(" ms.\r\n\n");                                     //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(odor_delay);                                     //Print the current trigger-to-first-odor delay to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 72) {                                               //If the first byte of the incoming command is an "H"...
          mode[1] = 3;                                                      //Set the first mode to 14 to read the first byte of a 32-bit integer.
          mode[2] = 14;                                                     //Set the second mode to 15 to read the second byte of a 32-bit integer.
          mode[3] = 15;                                                     //Set the third mode to 16 to read the third byte of a 32-bit integer.
          mode[4] = 7;                                                      //Set the fourth mode to 7 to set the trigger-to-first-odor delay.
          mode[5] = 0;                                                      //Set the fifth mode to zero to reset and wait for another command.
        }   
        else if (val == 73) {                                               //If the first byte of the incoming command is a "I"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Onset-to-onset ISI = ");                          //Write a message to the serial line indicating that the onset-to-onset inter-odor interval will follow.
            Serial.print(odor_isi);                                         //Print the onset-to-onset inter-odor interval to the serial line.
            Serial.print(" ms.\r\n\n");                                     //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(odor_isi);                                       //Print the current onset-to-onset inter-odor interval to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 74) {                                               //If the first byte of the incoming command is an "J"...
          mode[1] = 3;                                                      //Set the first mode to 14 to read the first byte of a 32-bit integer.
          mode[2] = 14;                                                     //Set the second mode to 15 to read the second byte of a 32-bit integer.
          mode[3] = 15;                                                     //Set the third mode to 16 to read the third byte of a 32-bit integer.
          mode[4] = 8;                                                      //Set the fourth mode to 8 to set the onset-to-onset inter-odor interval.
          mode[5] = 0;                                                      //Set the fifth mode to zero to reset and wait for another command.
        }
        else if (val == 75) {                                               //If the first byte of the incoming command is a "K"...
          if (debug == 1) {                                                 //If the program is running in debugging mode...
            Serial.print("Current odor sequence: ");                        //Write a message to the serial line indicating that the odor sequence will follow.
            for (i = 0; i < num_odors; i++) {                               //Step through all the odors in the odor queue.
              Serial.print(queue[i]);                                       //Print each odor in the odor queue to the serial line.
              Serial.print(" ");                                            //Print a space to the serial line.
            }
            Serial.print("\r\n\n");                                         //Finish the message with a carriage return and two new line indicators.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            for (i = 0; i < num_odors; i++) {                               //Step through all the odors in the odor queue.
              Serial.println(queue[i]);                                     //Print each odor in the odor queue.
            }
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 76) {                                               //If the first byte of the incoming command is a "L"...
          mode[1] = 9;                                                      //Set the first mode to 9 to read in the number of odors to follow.
        }
        else if (val == 77) {                                               //If the first byte of the incoming command is a "M"...
          mode[1] = 12;                                                     //Set the first mode to 12 to set the enable/disable value.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 78) {                                               //If the first byte of the incoming command is a "N"...          
          Serial.println(enable);                                           //Print the current value of the enable variable to the serial line.
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 79) {                                               //If the first byte of the incoming command is a "O"...          
          mode[1] = 13;                                                     //Set the first mode to 13 to set the trigger mode.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 80) {                                               //If the first byte of the incoming command is a "P"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Current trigger mode =  ");                       //Write a message to the serial line indicating that the current trigger mode will follow.
            Serial.print(trigger_mode);                                     //Print the trigger mode to the serial line.
            Serial.print(".\r\n\n");                                        //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(trigger_mode);                                   //Print the current trigger mode to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 81) {                                               //If the first byte of the incoming command is a "Q"...     
          delay(1);                                                         //Pause for 1 millisecond to let the serial queue advance.
          val = Serial.read();                                              //Read in the next byte, which specifies the block index for this portion of the odor name string.
          if (val != -1) {                                                  //If the read byte is a valid block index...
            eeprom_address = 2 + 50*(val - 48*debug);                       //Set the starting position in the EEPROM for this block.
            while (val > 0) {                                               //Loop until there's no more characters of the odor name character string available on the serial line.
              val = Serial.read();                                          //Read in the next byte of the odor name character string.
              if (val > 0) {                                                //If there's a byte to write to the EEPROM...
                EEPROM.write(eeprom_address,val);                           //Write the byte to the current position in the EEPROM.
                eeprom_address = eeprom_address + 1;                        //Advance the current position in the EEPROM.
              }
            }
            EEPROM.write(eeprom_address,0);                                 //Write a zero into the current position in the EEPROM to mark the end of the odor name string.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command.
        }
        else if (val == 82) {                                               //If the first byte of the incoming command is a "R"...          
          delay(1);                                                         //Pause for 1 millisecond to let the serial queue advance.
          val = Serial.read();                                              //Read in the next byte, which specifies the block index for the desired part of the odor name string.
          if (val != -1) {                                                  //If the read byte is a valid block index...
            eeprom_address = 2 + 50*(val - 48*debug);                       //Set the starting position in the EEPROM for the desired block.
            b = eeprom_address + 50;                                        //Set the stopping position in the EEPROM for the desired block.
            while ((val != 0) && (eeprom_address < b)) {                    //Loop until the end of the block or until a zero marks the end of the odor name string in the EEPROM.
              val = EEPROM.read(eeprom_address);                            //Read in the next byte of the odor name character string from the EEPROM.
              Serial.write(val);                                            //Write each character to to the serial line.
              eeprom_address = eeprom_address + 1;                          //Advance the current position in the EEPROM.
            }
          }
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("\r\n");                                           //Finish the odor name string with a carriage return and a new line indicator.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command.
        }
        else if (val == 90) {                                               //If the first byte of the incoming command is a "Z"...          
          debug = 1;                                                        //Set the debug variable to 1 to put the program into debug mode.
          Serial.println("Program now running in debug mode.");             //Print a message to the serial line that the progam is now in debug mode.
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }        
        else if (val == 49) {                                               //If the first byte of the incoming command is a "1"...          
          mode[1] = 101;                                                    //Set the first mode to 101 to read the digital state of an IR input.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 50) {                                               //If the first byte of the incoming command is a "2"...          
          mode[1] = 102;                                                    //Set the first mode to 102 to read the analog reading from an IR input.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 51) {                                               //If the first byte of the incoming command is a "3"...          
          mode[1] = 103;                                                    //Set the first mode to 103 to send a feeding/water output pulse.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }
        else if (val == 52) {                                               //If the first byte of the incoming command is a "4"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Feeding/water trigger duration = ");              //Write a message to the serial line indicating that the feeding/water trigger duration will follow.
            Serial.print(feed_dur);                                         //Print the feeding/water trigger duration to the serial line.
            Serial.print(" ms.\r\n\n");                                     //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(feed_dur);                                       //Print the current feeding/water trigger duration to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 53) {                                               //If the first byte of the incoming command is an "5"...
          mode[1] = 3;                                                      //Set the first mode to 1 to read the first byte of a 16-bit integer.
          mode[2] = 104;                                                    //Set the second mode to 104 to set the feeding/water pulse duration.
          mode[3] = 0;                                                      //Set the third mode to zero to reset and wait for another command.
        }   
        else if (val == 54) {                                               //If the first byte of the incoming command is a "6"...          
          digitalWrite(stim_pin,HIGH);                                      //Set the stimulator output high.
          stim_off = millis() + stim_dur;                                   //Set the off time for the stimulator pulse.
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.println("Triggering stimulation.");                      //Print a message to the serial line saying that a stimulation trigger pulse was sent.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 55) {                                               //If the first byte of the incoming command is a "7"...          
          if (debug == 1) {                                                 //If the program is in debugging mode...
            Serial.print("Stimulator trigger duration = ");                 //Write a message to the serial line indicating that the stimulator trigger duration will follow.
            Serial.print(stim_dur);                                         //Print the stimulator trigger duration to the serial line.
            Serial.print(" ms.\r\n\n");                                     //Print a millisecond units label, a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the program isn't in debugging mode...
            Serial.println(stim_dur);                                       //Print the current stimulator trigger duration to the serial line.
          }
          mode[0] = 0;                                                      //Reset the mode back to zero to wait for another command (since this is a single-character command).
        }
        else if (val == 56) {                                               //If the first byte of the incoming command is an "8"...
          mode[1] = 3;                                                      //Set the first mode to 1 to read the first byte of a 16-bit integer.
          mode[2] = 105;                                                    //Set the second mode to 105 to set the stimulator pulse duration.
          mode[3] = 0;                                                      //Set the third mode to zero to reset and wait for another command.
        }   
        else if (val == 57) {                                               //If the first byte of the incoming command is an "9"...
          mode[1] = 106;                                                    //Set the first mode to 106 to turn on/off the overhead cage lights.
          mode[2] = 0;                                                      //Set the second mode to zero to reset and wait for another command.
        }   
        else {                                                              //Otherwise, if the first character of the command isn't recognized...
          mode[0] = 0;                                                      //Reset the first mode back to zero to wait for another command.
        }
        break;
        
//THE FOLLOWING CASES OF THE MODE VARIABLE ARE EXECUTED IN THE ORDER SPECIFIED BY THE ABOVE COMMANDS.

      case 1:                                                               //When the mode equals 1, read a 16-bit integer out of a specified EEPROM address.
        byteA = EEPROM.read(eeprom_address);                                //Read the first byte of the 16-bit integer from the specified EEPROM address.
        val = EEPROM.read(eeprom_address+1);                                //Read the second byte of the 16-bit integer from the following EEPRROM address.
        byteA = (byteA << 8);                                               //Bitshift the first byte 8 bits to the left.
        val = byteA + val;                                                  //Add the bitshifted first byte to the second byte to find the stored 16-bit integer.
        Serial.println(val);                                                //Return the stored 16-bit integer to the user.        
        break;
      case 2:                                                               //When the mode equals 2, write a 16-bit integer to a specified EEPROM addresse.
        EEPROM.write(eeprom_address,byteA);                                 //Write the first byte of the 16-bit integer in the EEPROM.
        EEPROM.write(eeprom_address+1,val);                                 //Write the second byte of the 16-bit integer in the EEPROM (the read value is the second byte).
        mode[0] = 0;                                                        //Reset the first mode back to zero to wait for another command.
        break;
      case 3:                                                               //When the mode equals 3, the read value is the first bit of a 16-bit integer.
        byteA = val;                                                        //Save the read value to the byteA variable.
        break;
      case 4:                                                               //When the mode equals 4, read a byte out of a specified EEPROM address.
        val = EEPROM.read(eeprom_address);                                  //Read the byte out of the specified EEPRROM address.
        Serial.println(val);                                                //Return the stored byte to the user.        
        break;
      case 5:                                                               //When the mode equals 5, write the most recently read byte to specified EEPROM address.
        EEPROM.write(eeprom_address,val);                                   //Write the first byte of the 16-bit integer in the EEPROM.
        break;
      case 6:                                                               //When the mode equals 6, we're setting the odor duration.
        odor_dur = (byteA << 24) + (byteB << 16) + (byteC << 8) + val;      //Set the odor duration, in milliseconds, to the inputted 32-bit integer.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Odor duration = ");                                 //Write a message to the serial line indicating that the odor duration will follow.
          Serial.print(odor_dur);                                           //Print the odor duration to the serial line.
          Serial.print(" ms.\r\n\n");                                       //Print a millisecond units label, a carriage return, and two new line commands.
        }
        break;
      case 7:                                                               //When the mode equals 7, we're setting the trigger-to-odor delay.
        odor_delay = (byteA << 24) + (byteB << 16) + (byteC << 8) + val;    //Set the trigger-to-odor delay, in milliseconds, to the inputted 32-bit integer.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Trigger-to-odor-onset delay = ");                   //Write a message to the serial line indicating that the trigger-to-first-odor delay will follow.
          Serial.print(odor_delay);                                         //Print the trigger-to-first-odor delay to the serial line.
          Serial.print(" ms.\r\n\n");                                       //Print a millisecond units label, a carriage return, and two new line commands.
        }
        break;
      case 8:                                                               //When the mode equals 8, we're setting the onset-to-onset inter-odor interval.
        odor_isi = (byteA << 24) + (byteB << 16) + (byteC << 8) + val;      //Set the onset-to-onset inter-odor interval, in milliseconds, to the inputted 32-bit integer.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Onset-to-onset ISI = ");                            //Write a message to the serial line indicating that the onset-to-onset inter-odor interval will follow.
          Serial.print(odor_isi);                                           //Print the onset-to-onset inter-odor interval to the serial line.
          Serial.print(" ms.\r\n\n");                                       //Print a millisecond units label, a carriage return, and two new line commands.
        }
        break;
      case 9:                                                               //When the mode equals 9, set the number of odors in the odor queue.
        num_odors = val - 48*debug;                                         //Set the number of odors to the last read byte.
        if (num_odors > 100) {                                              //If the user specified an odor number of more than 100...
          num_odors = 100;                                                  //Set the number of odors to the maximum number of 100.
        }
        for (i = 0; i < num_odors; i++) {                                   //Step through the desired number of odors.
          mode[i+1] = 10;                                                   //Set enough mode steps to 10 to read in all of the specified odors.
        }
        mode[num_odors+1] = 11;                                             //Set the second-to-last mode to 11 to prepare the multiplexors for the first odor.
        mode[num_odors+2] = 0;                                              //Set the last mode to zero to reset and wait for another command.
        cur_odor = 0;                                                       //Set the current odor index to 0.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Loading odor sequence: ");                          //Write a message to the serial line to show the loaded odor sequence.
        }
        break;
      case 10:                                                              //When the mode equals 10, save the read byte odor number to the odor queue.        
        queue[cur_odor] = val - 48*debug;                                   //Save the byte to the odor queue.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print(queue[cur_odor]);                                    //Write a message to the serial line to the odor added to the sequence.
          Serial.print(" ");                                                //Print a space to the serial line.
        }
        cur_odor = cur_odor + 1;                                            //Increment the current odor index.
        break;
      case 11:                                                              //When the mode equals 11, prepare the multiplexors for the first odor.
        cur_odor = 0;                                                       //Set the current odor to the first odor.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("\r\n\n");                                           //Finish the odor sequence message with a carriage return and two new line indicators.
        }
        Prepare_Multiplexors();                                             //Call the function to prepare the multiplexors for the next odor.
        break;
      case 12:                                                              //When the mode equals 12, enable or disable odor presentation.
        if (num_odors > 0) {                                                //If an odor queue has already been entered...
          enable = val - 48*debug;                                          //Set the enable variable to the last entered byte (should be 0 or 1).
          Disable_Multiplexors();                                           //Call the function to disable the multiplexors, whether we're enabling or disabling.
        }
        if (enable == 1) {                                                  //If the enable variable has been set high to present odors...
          next_on = millis() + odor_delay;                                  //Set the first odor to come on after the trigger-to-odor delay.
          next_off = next_on + odor_dur;                                    //Set the first odor to cease after the desired odor duration.
          cur_odor = 0;                                                     //Set the current odor to the first odor.
          digitalWrite(trigger_led,HIGH);                                   //Turn on the trigger indicator LED.
        }
        else {                                                              //Otherwise, if the enable variable has been set to low...
          digitalWrite(trigger_led,LOW);                                    //Turn off the trigger indicator LED.
        }
        break;
      case 13:                                                              //When the mode equals 13, set the trigger mode to the entered value.
        trigger_mode = val - 48*debug;                                      //Set the trigger mode variable to the last entered byte (should be 0, 1, or 2).
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Trigger mode set to ");                             //Write a message to the serial line indicating that the trigger mode will follow.
          Serial.print(trigger_mode);                                       //Print the trigger mode to the serial line.
          Serial.print("\r\n\n");                                           //Finish the message with a carriage return and two new line indicators.
        }
        break;
      case 14:                                                              //When the mode equals 14, the read value is the second byte of a 32-bit integer.
        byteB = val;                                                        //Save the read value to the byteB variable.
        break;
      case 15:                                                              //When the mode equals 15, the read value is the third byte of a 32-bit integer.
        byteC = val;                                                        //Save the read value to the byteC variable.
        break;
      case 101:                                                             //When the mode equals 101, return the digital state of an IR input.
        val = val - 48*debug - 1;                                           //Set the digital IR input number to the last entered byte.
        byteA = digitalRead(digital_ir_pins[val]);                          //Read in the digital state of the specified input.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("IR Input #");                                       //Write a message to the serial line indicating that the IR's digital state will follow.
          Serial.print(val+1);                                              //Print the IR input number to the serial line.
          Serial.print(" is ");                                             //Write an "is" to the serial line.
          if (byteA == 0) {                                                 //If the digital value of the input is zero...
            Serial.print("BLOCKED.\r\n\n");                                 //Write a "blocked" message to the serial line.
          }
          else {                                                            //Otherwise, if the digital value of the input is one...
            Serial.print("NOT BLOCKED.\r\n\n");                             //Write a "not blocked" message to the serial line.
          }
        }
        else {                                                              //Otherwise, if the program isn't in debugging mode...
          Serial.println(byteA);                                            //Simply print the digital value to the serial line.
        }
        break;
      case 102:                                                             //When the mode equals 102, return the analog reading from an IR input.
        val = val - 48*debug - 1;                                           //Set the analog IR input number to the last entered byte.
        byteA = analogRead(analog_ir_pins[val]);                            //Read in the analog reading from the specified input.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("IR Input #");                                       //Write a message to the serial line indicating that the IR's analog reading will follow.
          Serial.print(val+1);                                              //Print the IR input number to the serial line.
          Serial.print(" reads ");                                          //Write an "is" to the serial line.
          Serial.print(byteA);                                              //Print the analog reading to the serial line.
          Serial.print("\r\n\n");                                           //Print a carriage return and two new line commands.
        }
        else {                                                              //Otherwise, if the program isn't in debugging mode...
          Serial.println(byteA);                                            //Simply print the digital value to the serial line.
        }
        break;
      case 103:                                                             //When the mode equals 103, send a feeder/water trigger pulse.
        val = val - 48*debug - 1;                                           //Set the feeder output number to the last entered byte.
        digitalWrite(feeder_pins[val],HIGH);                                //Set the specified feeder output line high.
        if (val == 0) {                                                     //If the first feeder is being triggered...
          feed_1_off = millis() + feed_dur;                                 //Set the off time for the feeder/water pulse to output #1.
        }
        else {                                                              //Otherwise, if the second feeder is being triggered.
          feed_2_off= millis() + feed_dur;                                  //Set the off time for the feeder/water pulse to output #2.
        }
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Feeding/water triggered on feeder #");              //Write a message to the serial line saying that the specified feeder was triggered.
          Serial.print(val+1);                                              //Print the feeder output number to the serial line.
          Serial.print(".\r\n\n");                                          //Print a carriage return and two new line commands.
        }
        break;
      case 104:                                                             //When the mode equals 104, we're setting the feeding/water pulse duration.
        feed_dur = (byteA << 8) + val;                                      //Set the feeding/water pulse duration, in milliseconds, to the inputted 16-bit integer.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Feeding/water trigger duration = ");                //Write a message to the serial line indicating that the feeding/water pulse duration will follow.
          Serial.print(feed_dur);                                           //Print the feeding/water pulse duration to the serial line.
          Serial.print(" ms.\r\n\n");                                       //Print a millisecond units label, a carriage return, and two new line commands.
        }
        break;
      case 105:                                                             //When the mode equals 105, we're setting the stimulator output pulse duration.
        stim_dur = (byteA << 8) + val;                                      //Set the stimulator output pulse duration, in milliseconds, to the inputted 16-bit integer.
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Stimulator output trigger duration = ");            //Write a message to the serial line indicating that the stimulator output pulse duration will follow.
          Serial.print(stim_dur);                                           //Print the stimulator output pulse duration to the serial line.
          Serial.print(" ms.\r\n\n");                                       //Print a millisecond units label, a carriage return, and two new line commands.
        }
        break;
      case 106:                                                             //When the mode equals 106, we're turning on/off the overhead cage lights.
        val = val - 48*debug;                                               //Grab the specified on/off value for the overhead cage lights (0 = off, 1 = on);
        if (val == 1) {                                                     //If the read value was 1...
          digitalWrite(lights_pin,HIGH);                                    //Set the digital output high to turn on the overhead cage lights.
        }
        else {                                                              //Otherwise, if the read value was 0...
          digitalWrite(lights_pin,LOW);                                     //Set the digital output low to turn off the overhead cage lights.
        }
        if (debug == 1) {                                                   //If the program is in debugging mode...
          Serial.print("Cage lights are now ");                             //Write a message to the serial line saying the status of the cage lights.
          if (val == 1) {                                                   //If the read value was 1...
            Serial.print("ON.\r\n\n");                                      //Print "ON", a carriage return, and two new line commands.
          }
          else {                                                            //Otherwise, if the read value was 0...
            Serial.print("OFF.\r\n\n");                                     //Print "OFF", a carriage return, and two new line commands.
          }
        }
        break;
    }
    if (mode[0] != 0) {                                                     //If there's more mode commands to execute...
      for (i = 0; i < 102; i++) {                                           //Step through all of the remaining modes.
        mode[i] = mode[i+1];                                                //Shift each remaining mode command forward one step.
      }
    }
  }
    
  if ((stim_off > 0) && (millis() > stim_off)) {                            //If the stimulation trigger is high and it's time to reset it low...
    digitalWrite(stim_pin,LOW);                                             //Set the stimulator output low.
    stim_off = 0;                                                           //Set the stimulation pulse timing variable back to zero.
  }
  if ((feed_1_off > 0) && (millis() > feed_1_off)) {                        //If the feeder #1 output is high and it's time to reset it low...
    digitalWrite(feeder_pins[0],LOW);                                       //Set the feeder #1 output output low.
    feed_1_off = 0;                                                         //Set the feeder #1 pulse timing variable back to zero.
  }
  if ((feed_2_off > 0) && (millis() > feed_2_off)) {                        //If the feeder #2 output is high and it's time to reset it low...
    digitalWrite(feeder_pins[1],LOW);                                       //Set the feeder #2 output output low.
    feed_2_off = 0;                                                         //Set the feeder #2 pulse timing variable back to zero.
  }
  
  if ((enable == 1) && (millis() > next_on)) {                              //If odor presentation is enabled and it's time to present the current odor...
    Enable_Multiplexors();                                                  //Call the function to enable the multiplexors.    
    next_on = next_on + odor_isi;                                           //Set the next odor to come on after the onset-to-onset inter-odor interval.
  }
  else if ((enable == 1) && (millis() > next_off)) {                        //If odor presentation is enabled and it's time to cease the current odor...
    Disable_Multiplexors();                                                 //Call the function to disable the multiplexors.
    cur_odor = cur_odor + 1;                                                //Increment the odor index.
    next_off = next_off + odor_isi;                                         //Set the next odor to cease after the desired odor duration.
    if (cur_odor == num_odors) {                                            //If the previous odor was the last in the odor queue...     
      cur_odor = 0;                                                         //Set the first odor as the current odor.
      enable = 0;                                                           //Set the enable variable to zero.
      digitalWrite(trigger_led,LOW);                                        //Turn off the trigger indicator LED.
    }
    Prepare_Multiplexors();                                                 //Call the function to prepare the multiplexors for the next odor.
  }
  
  val = digitalRead(trigger_in);                                            //Grab the value of the external trigger input.
  if ((val > ext_trigger_state) && (trigger_mode != 0)) {                   //If a rising edge is detected on the external trigger line and hardware triggering is enabled...
    Disable_Multiplexors();                                                 //Call the function to disable the multiplexors, whether we're enabling or disabling.
    if ((trigger_mode == 1) && (enable == 1)) {                             //If the hardware trigger mode is set to on/off triggers and odors are currently enabled...
      enable = 0;                                                           //Set the enable variable to zero.
      digitalWrite(trigger_led,LOW);                                        //Turn off the trigger indicator LED.
      if (debug == 1) {                                                     //If the program is in debugging mode...
        Serial.println("External OFF trigger detected.");                   //Write a message to the serial line indicating that an external OFF trigger was detected.
      }
    }
    else if (num_odors > 0) {                                               //Otherwise, if the trigger is for odor onset and an odor queue has already been entered...
      enable = 1;                                                           //Set the enable variable to one.
      next_on = millis() + odor_delay;                                      //Set the first odor to come on after the trigger-to-odor delay.
      next_off = next_on + odor_dur;                                        //Set the first odor to cease after the desired odor duration.
      cur_odor = 0;                                                         //Set the current odor to the first odor.
      digitalWrite(trigger_led,HIGH);                                       //Turn on the trigger indicator LED.
      if (debug == 1) {                                                     //If the program is in debugging mode...
        Serial.println("External ON trigger detected.");                    //Write a message to the serial line indicating that an external ON trigger was detected.
      }
    }
  }
  else if ((val < ext_trigger_state) && (trigger_mode == 2)) {              //If a falling edge is detected on the external trigger line and the trigger mode is set to enabled-while-high...
    Disable_Multiplexors();                                                 //Call the function to disable the multiplexors.
    enable = 0;                                                             //Set the enable variable to zero.
    digitalWrite(trigger_led,LOW);                                          //Turn off the trigger indicator LED.
    if (debug == 1) {                                                       //If the program is in debugging mode...
      Serial.println("External OFF trigger detected.");                     //Write a message to the serial line indicating that an external OFF trigger was detected.
    }
  }
  if (millis() > trigger_debounce) {                                        //If the debounce time has passed since the last external trigger event...
    ext_trigger_state = val;                                                //Save the current external trigger value for comparison on the next loop.
    trigger_debounce = millis() + debounce;                                 //Set the debounce window to prevent repeated triggering.
  }
}


//This subfunction prepares the multiplexors for the next odor.
void Prepare_Multiplexors() {
  if (debug == 1) {                                                         //If the program is running in debugging mode...
    Serial.print("Prepping Odor #");                                        //Write a message to the serial line that an odor is being prepared on the multiplexors.
    Serial.print(queue[cur_odor]);                                          //Write the odor number to the serial line.
    Serial.print("\r\n");                                                   //Finish the message with a carriage return and a new line indicator.
  }
  val = queue[cur_odor];                                                    //Save the current odor in a temporary matrix.
  mux_on[0] = 0;                                                            //Set multiplexor #1 to be default disabled.
  mux_on[1] = 0;                                                            //Set multiplexor #2 to be default disabled.
  mux_on[2] = 0;                                                            //Set multiplexor #3 to be default disabled.
  if (val <= 8) {                                                           //If the desired odor is on the first multiplexor...
    j = 0;                                                                  //Set the starting index for mapping the odor bits to the correct multiplexor inputs.
    mux_on[0] = 1;                                                          //Set the first multiplexor to be enabled.      
    val = val - 1;                                                          //Subtract 1 from the current odor number to get the correct bitmask.
  }
  else if ((val > 8) & (val <= 16)) {                                       //If the desired odor is on the second multiplexor...
    j = 3;                                                                  //Set the starting index for mapping the odor bits to the correct multiplexor inputs.
    mux_on[1] = 1;                                                          //Set the second multiplexor to be enabled.     
    val = val - 9;                                                          //Subtract 9 from the current odor number to get the correct bitmask.
  }
  else if (val > 16) {                                                      //If the desired odor is on the third multiplexor...
    j = 6;                                                                  //Set the starting index for mapping the odor bits to the correct multiplexor inputs.
    mux_on[2] = 1;                                                          //Set the second multiplexor to be enabled.  
    val = val - 17;                                                         //Subtract 1 from the current odor number to get the correct bitmask.
  }
  for (i = 0; i <= 2; i++) {                                                //Step through each of the 3 bits specifying the multiplexor input values.
    b = bitRead(val,i);                                                     //Read in the value of each bit specifying a multiplexor input value.
    if (b == 1) {                                                           //If the bit is high...
      digitalWrite(valves[i+j],HIGH);                                       //Set that multiplexor input high.
    }
    else {                                                                  //Otherwise, if the bit is low...
      digitalWrite(valves[i+j],LOW);                                        //Set that multiplexor input low.
    }
  }
}


//This subfunction enables the multiplexors.
void Enable_Multiplexors() {
  if (debug == 1) {                                                         //If the program is running in debugging mode...
    Serial.print("Enabling Multiplexors to present Odor #");                //Write a message to the serial line that the multiplexors are being enabled.
    Serial.print(queue[cur_odor]);                                          //Write the odor number to the serial line.
    Serial.print("\r\n");                                                   //Finish the message with a carriage return and a new line indicator.
  }
  for (i = 0; i < 5; i++) {                                                 //Step through the multiplexor enable outputs and the indicator output.
    if (mux_on[i] == 1) {                                                   //If the multiplexor is marked for enabling, or the indicator output is set for enabling...
      digitalWrite(mux_enable[i],HIGH);                                     //Set the digital output line high.
    }
    else {                                                                  //Otherwise, if the multiplexor is marked for disabling, or the indicator output is set for disabling...
      digitalWrite(mux_enable[i],LOW);                                      //Set the digital output line low.
    }
  }
}


//This subfunction disables the multiplexors.
void Disable_Multiplexors() {
  if (debug == 1) {                                                         //If the program is running in debugging mode...
    Serial.print("Disabling Multiplexors\r\n\n");                           //Write a message to the serial line that the multiplexors are being disabled.
  }
  for (i = 0; i < 5; i++) {                                                 //Step through the multiplexor enable outputs and the indicator output.
    digitalWrite(mux_enable[i],LOW);                                        //Set the digital output line low.
  }
}
